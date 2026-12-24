import tempfile
import unittest
from pathlib import Path
from tools.inicio import exports


class LocalExports(unittest.TestCase):
    def test_only_inputs(self):
        with tempfile.TemporaryDirectory() as temp:
            parent = Path(temp) / "DRILLVERSE"
            repo = parent / "repo"
            for name in ("snapshots", "builds", "places/historico"):
                (repo / name).mkdir(parents=True)
            selected = {parent / "original.rbxlx", repo / "map.RBXL",
                        repo / "snapshots/main.rbxlx"}
            for file in selected | {repo / "builds/world.rbxlx",
                                    repo / "places/historico/old.rbxlx",
                                    repo / "main.rbxlx.lock"}:
                file.touch()
            self.assertEqual(set(exports(repo)), selected)
