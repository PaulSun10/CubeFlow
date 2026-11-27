use std::ffi::{CString, c_char};
use std::panic::catch_unwind;
use std::ptr;
use std::sync::LazyLock;
use std::time::Duration;
use tnoodle::puzzle::{CubePuzzle, FtoPuzzle};
use tnoodle::scrambles::{PuzzleRegistry, Scrambler};

const THREE_SEARCH: Duration = Duration::from_millis(200);

static THREE: LazyLock<Scrambler> =
    LazyLock::new(|| Scrambler::Cube(CubePuzzle::three_by_three().with_min_search_time(THREE_SEARCH)));
static THREE_FM: LazyLock<Scrambler> = LazyLock::new(|| {
    Scrambler::Cube(CubePuzzle::three_by_three_fewest_moves().with_min_search_time(THREE_SEARCH))
});
static THREE_NI: LazyLock<Scrambler> = LazyLock::new(|| {
    Scrambler::Cube(CubePuzzle::three_by_three_no_inspection().with_min_search_time(THREE_SEARCH))
});

thread_local! {
    // Upstream shares immutable tables globally but retains scratch by thread ID
    // on each puzzle instance. Tie that instance to the GCD worker's lifetime.
    static FOUR: Scrambler = Scrambler::Cube(CubePuzzle::four_by_four());
    static FOUR_NI: Scrambler = Scrambler::Cube(CubePuzzle::four_by_four_no_inspection());
    static FTO: Scrambler = Scrambler::Fto(FtoPuzzle::new());
}

fn generate(registry: PuzzleRegistry) -> String {
    match registry {
        PuzzleRegistry::Three => THREE.generate_scramble(),
        PuzzleRegistry::ThreeFm => THREE_FM.generate_scramble(),
        PuzzleRegistry::ThreeNi => THREE_NI.generate_scramble(),
        PuzzleRegistry::Four => FOUR.with(Scrambler::generate_scramble),
        PuzzleRegistry::FourNi => FOUR_NI.with(Scrambler::generate_scramble),
        PuzzleRegistry::Fto => FTO.with(Scrambler::generate_scramble),
        puzzle => puzzle.scrambler().generate_scramble(),
    }
}

// These IDs are CubeFlow's ABI, not the upstream enum order.
const PUZZLES: [PuzzleRegistry; 17] = [
    PuzzleRegistry::Two, PuzzleRegistry::Three, PuzzleRegistry::Four,
    PuzzleRegistry::Five, PuzzleRegistry::Six, PuzzleRegistry::Seven,
    PuzzleRegistry::Sq1, PuzzleRegistry::Mega, PuzzleRegistry::Pyra,
    PuzzleRegistry::Clock, PuzzleRegistry::Skewb, PuzzleRegistry::ThreeFm,
    PuzzleRegistry::ThreeNi, PuzzleRegistry::FourNi, PuzzleRegistry::FiveNi,
    PuzzleRegistry::Fto, PuzzleRegistry::FourFast,
];

fn owned_string(f: impl FnOnce() -> Option<String> + std::panic::UnwindSafe) -> *mut c_char {
    match catch_unwind(|| f().filter(|s| !s.is_empty()).and_then(|s| CString::new(s).ok())) {
        Ok(Some(s)) => s.into_raw(),
        _ => ptr::null_mut(),
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn cubeflow_scramble_generate(puzzle: u32) -> *mut c_char {
    owned_string(|| PUZZLES.get(puzzle as usize).copied().map(generate))
}

/// # Safety
/// Pass null or an unmodified live allocation from cubeflow_scramble_generate,
/// exactly once. The caller must not access the string after this call.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn cubeflow_scramble_free(scramble: *mut c_char) {
    if !scramble.is_null() {
        drop(unsafe { CString::from_raw(scramble) });
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::ffi::CStr;

    fn through_abi(id: u32) -> String {
        let ptr = cubeflow_scramble_generate(id);
        assert!(!ptr.is_null(), "puzzle {id}");
        unsafe {
            let result = CStr::from_ptr(ptr).to_string_lossy().into_owned();
            cubeflow_scramble_free(ptr);
            result
        }
    }

    #[test]
    fn every_abi_id_replays_to_a_legal_non_solved_state() {
        for (id, puzzle) in PUZZLES.iter().enumerate() {
            let result = through_abi(id as u32);
            let scrambler = puzzle.scrambler();
            assert!(!scrambler.is_solved_by(&result).unwrap(), "{puzzle:?}");
            assert!(
                scrambler.solve_scramble_in(&result, scrambler.wca_min_scramble_distance() - 1)
                    .unwrap().is_none(), "{puzzle:?}"
            );
            if *puzzle == PuzzleRegistry::Clock {
                assert_eq!(result.split_whitespace().count(), 15);
                assert_eq!(result.split_whitespace().nth(9), Some("y2"));
            }
            if *puzzle == PuzzleRegistry::ThreeFm {
                assert!(result.starts_with("R' U' F ") && result.ends_with(" R' U' F"));
            }
        }
    }

    #[test]
    fn errors_are_null_and_cannot_unwind() {
        assert!(cubeflow_scramble_generate(u32::MAX).is_null());
        assert!(owned_string(|| Some(String::from("a\0b"))).is_null());
        assert!(owned_string(|| panic!("test unwind boundary")).is_null());
        unsafe { cubeflow_scramble_free(ptr::null_mut()) }
    }

    #[test]
    fn simultaneous_callers_own_separate_scrambles() {
        let results = std::thread::scope(|scope| {
            let one = scope.spawn(|| through_abi(15));
            let two = scope.spawn(|| through_abi(15));
            [one.join().unwrap(), two.join().unwrap()]
        });
        for value in &results {
            assert!(!PuzzleRegistry::Fto.scrambler().is_solved_by(value).unwrap());
        }
        assert_ne!(results[0], results[1]);
    }

    #[test]
    fn upstream_solves_recorded_difficult_fto_targets_exactly() {
        use tnoodle::fto3phase::{Search, from_alg};
        let search = Search::new();
        let mut count = 0;
        for row in include_str!("../../CubeFlowTests/Fixtures/fto-rust-replay.tsv").lines() {
            let mut columns = row.split('\t');
            let seed = columns.next().unwrap();
            let target = from_alg(columns.next().unwrap());
            let reference = columns.next().unwrap();
            let scramble = search.solution(&target);
            assert!(Search::validate_solution(&scramble, &target), "seed {seed}");
            assert!(Search::validate_solution(reference, &target), "recorded seed {seed}");
            count += 1;
        }
        assert_eq!(count, 27);
    }
}
