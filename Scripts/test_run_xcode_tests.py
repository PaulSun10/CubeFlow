import importlib.util
import io
import sys
import unittest
from pathlib import Path


spec = importlib.util.spec_from_file_location("runner", Path(__file__).with_name("run-xcode-tests.py"))
runner = importlib.util.module_from_spec(spec)
spec.loader.exec_module(runner)


class TestRunner(unittest.TestCase):
    def invoke(self, source, timeout=8, stall=4):
        output = io.BytesIO()
        status = runner.run([sys.executable, "-u", "-c", source], output, timeout, stall)
        return status, output.getvalue()

    def test_preserves_output_and_exit_status(self):
        self.assertEqual(self.invoke("print('evidence'); raise SystemExit(65)"), (65, b"evidence\n"))

    def test_stops_repeated_successful_selector(self):
        status, output = self.invoke(
            "import time; "
            "print(\"Test Case '-[Target.Template testLaunch]' started.\"); "
            "print(\"Test Case '-[Target.Template testLaunch]' passed.\"); "
            "print(\"Test Case '-[Target.Template testLaunch]' started.\"); time.sleep(30)"
        )
        self.assertEqual(status, 124)
        self.assertIn(b"passed", output)

    def test_debug_chatter_does_not_extend_progress_deadline(self):
        status, _ = self.invoke("import time\nwhile True:\n print('debug trace'); time.sleep(.1)", stall=0.5)
        self.assertEqual(status, 124)

    def test_real_progress_does_not_extend_wall_clock_deadline(self):
        status, _ = self.invoke("import time\nwhile True:\n print('SwiftCompile working'); time.sleep(.1)", timeout=0.5)
        self.assertEqual(status, 124)


if __name__ == "__main__":
    unittest.main()
