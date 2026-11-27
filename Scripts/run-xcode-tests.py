#!/usr/bin/env python3
"""Bound a single, explicitly scoped Xcode test run; keep its complete log."""

import argparse
import os
import re
import selectors
import signal
import subprocess
import time
from collections import Counter


def run(command, log, timeout, stall):
    start = last_progress = time.monotonic()
    cases = Counter()
    case_start = re.compile(rb"^Test Case '(.+)' started\.")
    with subprocess.Popen(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                          start_new_session=True) as child, selectors.DefaultSelector() as ready:
        ready.register(child.stdout, selectors.EVENT_READ)
        pending = b""
        reason = None
        try:
            while True:
                now = time.monotonic()
                if now - start > timeout:
                    reason = "wall-clock deadline"
                    break
                if now - last_progress > stall:
                    reason = "no build/test progress"
                    break
                if not ready.select(timeout=1):
                    continue
                chunk = os.read(child.stdout.fileno(), 65536)
                if not chunk:
                    return child.wait(timeout=5)
                log.write(chunk)
                log.flush()
                lines = (pending + chunk).split(b"\n")
                pending = lines.pop()
                for line in lines:
                    match = case_start.match(line)
                    if match:
                        name = match[1]
                        cases[name] += 1
                        if cases[name] > 1:
                            reason = f"repeated XCTest selector: {name.decode(errors='replace')}"
                            break
                    if match or line.startswith((b"Test Case ", b"Test Suite ", b"SwiftCompile ",
                                                 b"SwiftEmitModule ", b"CompileC ", b"CompileSwift ",
                                                 b"Ld ", b"\xe2\x97\x87 Test ", b"\xe2\x9c\x94 Test ")):
                        last_progress = time.monotonic()
                if reason:
                    break
        except KeyboardInterrupt:
            reason = "interrupted"
        finally:
            if child.poll() is None:
                for sig, grace in ((signal.SIGINT, 12), (signal.SIGTERM, 5), (signal.SIGKILL, 5)):
                    try:
                        os.killpg(child.pid, sig)
                        child.wait(timeout=grace)
                        break
                    except subprocess.TimeoutExpired:
                        continue
                    except ProcessLookupError:
                        break
        print(f"Stopped after {time.monotonic() - start:.1f}s: {reason}", flush=True)
        return 124


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--timeout", type=int, default=900, help="maximum seconds")
    parser.add_argument("--stall", type=int, default=240, help="maximum seconds without progress")
    parser.add_argument("--log", required=True, help="new output log path")
    parser.add_argument("args", nargs=argparse.REMAINDER)
    options = parser.parse_args()
    args = options.args[1:] if options.args[:1] == ["--"] else options.args
    if not args or args[0] not in ("test", "test-without-building"):
        parser.error("provide test or test-without-building after --")
    if not any(arg.startswith("-only-testing:") and arg.split(":", 1)[1] for arg in args):
        parser.error("provide an explicit -only-testing: scope")
    if any(arg.startswith(("-test-iterations", "-retry-tests-on-failure",
                           "-run-tests-until-failure", "-parallel-testing-enabled")) for arg in args):
        parser.error("this runner controls iteration and parallelization")
    destinations = [args[index + 1] for index, arg in enumerate(args[:-1]) if arg == "-destination"]
    if (len(destinations) != 1 or not destinations[0].startswith("platform=iOS Simulator,")
            or "-destination-timeout" in args or options.timeout <= 0 or options.stall <= 0):
        parser.error("use one explicit iOS Simulator destination and positive timeouts")
    with open(options.log, "xb") as log:
        return run(["xcodebuild", *args, "-parallel-testing-enabled", "NO",
                    "-destination-timeout", "30"],
                   log, options.timeout, options.stall)


if __name__ == "__main__":
    raise SystemExit(main())
