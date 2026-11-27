import Foundation
import JavaScriptCore

// Historical JS baseline only. Compile with swiftc -O and supply an archived
// fto_engine.js from the pre-Rust checkpoint; it is no longer an app resource.
// Each sample reseeds only the harness RNG, retaining initialized solver tables.
let args = CommandLine.arguments
guard (5...6).contains(args.count), let count = Int(args[2]), let budget = Double(args[3]) else {
    fatalError("usage: benchmark-fto-jsc engine.js samples seconds label [comma-separated-node-count-seeds]")
}
let diagnosticSeeds = args.count == 6 ? args[5].split(separator: ",").map { UInt32($0)! } : []
precondition(diagnosticSeeds.isEmpty || diagnosticSeeds.count == count)
let context = JSContext()!
let source = try String(contentsOfFile: args[1], encoding: .utf8)
var diagnosticSource = source.replacingOccurrences(of: "solveFacelet: solveFacelet,",
    with: "metrics: function(){return [solver.tt1,solver.tt2,solver.tt3,solver.sol1.length,solver.sol2.length,solver.sol3.length];}, solveFacelet: solveFacelet,")
if !diagnosticSeeds.isEmpty {
    let constructor = "function Searcher(isSolved, getPrun, doMove, N_AXIS, N_POWER, ckmv) {"
    let search = "_.idaSearch = function(idx, maxl, lm, sol) {"
    precondition(diagnosticSource.contains(constructor) && diagnosticSource.contains(search))
    diagnosticSource = diagnosticSource.replacingOccurrences(of: constructor,
        with: constructor + "this.metricIndex=cubeFlowNodes.length;cubeFlowNodes.push(0);")
        .replacingOccurrences(of: search, with: search + "cubeFlowNodes[this.metricIndex]++;")
}
context.evaluateScript("var cubeFlowNodes=[];var performance={now:function(){return Date.now();}}; var module={exports:{}};" + diagnosticSource)
precondition(context.exception == nil)
context.evaluateScript("""
var seed=1, draws=0;
Math.random=function(){draws++;seed=(Math.imul(seed,1664525)+1013904223)>>>0;return seed/4294967296;};
function sample(s){seed=s;draws=0;cubeFlowNodes=cubeFlowNodes.map(function(){return 0;});var scramble=module.exports.generate();
var state=module.exports.state(scramble);
return JSON.stringify({scramble:scramble,state:state,draws:draws,phases:ftosolver.metrics(),nodes:cubeFlowNodes});}
""")
let begin = ProcessInfo.processInfo.systemUptime
func emit(_ record: [String: Any]) {
    let data = try! JSONSerialization.data(withJSONObject: record, options: [.sortedKeys])
    FileHandle.standardOutput.write(data + Data([10]))
}
emit(["kind":"environment", "label":args[4], "os":ProcessInfo.processInfo.operatingSystemVersionString,
      "engineBytes":source.utf8.count, "samplesRequested":count, "nodeInstrumentation":!diagnosticSeeds.isEmpty])
for index in 0..<count {
    if ProcessInfo.processInfo.systemUptime - begin > budget {
        emit(["kind":"budget","remainingUnstarted":count-index]); break
    }
    let seed = diagnosticSeeds.isEmpty ? UInt32(truncatingIfNeeded: 2_468_135 &+ index &* 104_729) : diagnosticSeeds[index]
    emit(["kind":"start","index":index,"seed":seed])
    let start = ProcessInfo.processInfo.systemUptime
    let result = context.objectForKeyedSubscript("sample")!.call(withArguments: [seed])!
    let ms = (ProcessInfo.processInfo.systemUptime-start)*1000
    guard context.exception == nil, let text=result.toString(),
          var record = try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String:Any],
          let state = record["state"] as? [Int], state.count == 72,
          (0..<8).allSatisfy({ color in state.filter{$0==color}.count == 9 }) else {
        emit(["kind":"failure","index":index,"ms":ms]); exit(1)
    }
    record["kind"]="complete"; record["index"]=index; record["seed"]=seed; record["ms"]=ms
    emit(record)
}
