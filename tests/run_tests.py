"""Runs the mod's offline tests: the modDesc.xml checks below, then tests/*_test.lua against the real
scripts/NoAICollisions.lua with the engine stubbed.

Every Lua test function gets a fresh Lua 5.1 runtime (lupa.lua51, the game's Lua version): tests/stubs.lua, then
the mod's scripts in modDesc.xml order, then tests/kit.lua, then the test file, which returns a table of test
functions. Check messages start with the IDs of the requirements they check (docs/specs).
Needs the lupa package (pip install lupa); the CI build runs it (test-command in .github/workflows/build.yml).

    python tests/run_tests.py                  the shipped mod
    python tests/run_tests.py --mod DIR        a copy of the mod in DIR (used for the mutation check)

Exit code 0 = everything passed.
"""
import glob
import os
import re
import sys
import xml.etree.ElementTree as ET

sys.dont_write_bytecode = True

try:
    import lupa.lua51 as lua_module  # real Lua 5.1, as in the game
except ImportError:  # older lupa: whatever Lua it was built with
    import lupa as lua_module

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
if "--mod" in sys.argv:
    ROOT = os.path.abspath(sys.argv[sys.argv.index("--mod") + 1])

# GIANTS' Lua knows `continue`; same replacement as .github/ci/fs25_mod.py (keeps the line numbers)
CONTINUE_RE = re.compile(r"(?<![\w.:'\"])continue(?![\w])")

LOADER = """
return function(src, name)
    local chunk, err = loadstring(src, name)
    if chunk == nil then error(err, 0) end
    return chunk()
end
"""


def read(path):
    with open(path, encoding="utf-8") as fh:
        return fh.read()


def mod_desc():
    return ET.parse(os.path.join(ROOT, "modDesc.xml")).getroot()


def scripts():
    return [e.get("filename") for e in mod_desc().iter("sourceFile")]


def runtime(test_file):
    lua = lua_module.LuaRuntime(unpack_returned_tuples=True)
    load = lua.execute(LOADER)
    load(read(os.path.join(HERE, "stubs.lua")), "@tests/stubs.lua")
    for rel in scripts():
        load(CONTINUE_RE.sub("do end", read(os.path.join(ROOT, rel))), "@" + rel)
    load(read(os.path.join(HERE, "kit.lua")), "@tests/kit.lua")
    tests = load(read(test_file), "@tests/" + os.path.basename(test_file))
    return lua, tests


# ---------------------------------------------------------------- modDesc.xml

def moddesc_tests():
    failures = []

    def check(ok, message):
        if not ok:
            failures.append(message)

    root = mod_desc()
    check(root.get("descVersion") == "116", "MOD-010 descVersion is 116")
    check(root.findtext("author") == "DTM Mods, PropaineX", "MOD-010 author is DTM Mods, PropaineX")
    check(root.findtext("title/en") == "No AI Collisions Pro Edition", "MOD-010 English title")
    mp = root.find("multiplayer")
    check(mp is not None and mp.get("supported") == "true", "MOD-010 multiplayer supported")
    check(root.findtext("iconFilename") == "icon_NoAICollisions.dds", "MOD-010 icon file name")
    check(os.path.isfile(os.path.join(ROOT, "icon_NoAICollisions.dds")), "MOD-010 the icon file ships")
    en = root.findtext("description/en") or ""
    de = root.findtext("description/de") or ""
    check(en.strip() != "" and de.strip() != "", "MOD-010 description in English and German")
    check(scripts() == ["scripts/NoAICollisions.lua"], "MOD-011 one script: scripts/NoAICollisions.lua")
    check(root.find("actions") is None and root.find("inputBinding") is None and root.find("l10n") is None,
          "MOD-012 no actions, no key bindings, no l10n texts")
    check("Hotkeys: none" in en, "MOD-012 the description says there are no hotkeys")
    # MOD-013: the numbers the description names
    check("after 2 seconds" in en and "for 2 seconds" in en, "MOD-013 the description names 2 seconds")
    check("for 2 seconds" in read(os.path.join(ROOT, "README.md")), "MOD-013 the README names 2 seconds")
    check("until they are 2 m apart" in read(os.path.join(ROOT, "PATCH_NOTES.md")), "MOD-013 the patch notes name 2 m")
    # the values behind these numbers are checked in helpers_test.lua and passthrough_test.lua (MOD-013)
    return failures


def main():
    failed = 0
    total = 0

    total += 1
    failures = moddesc_tests()
    if failures:
        failed += 1
        print("FAIL  moddesc: " + "; ".join(failures))
    else:
        print("ok    moddesc")

    for test_file in sorted(glob.glob(os.path.join(HERE, "*_test.lua"))):
        _, tests = runtime(test_file)
        names = sorted(tests.keys())
        for name in names:
            total += 1
            _, fresh = runtime(test_file)
            try:
                fresh[name]()
                print("ok    %s.%s" % (os.path.basename(test_file)[:-4], name))
            except lua_module.LuaError as err:
                failed += 1
                print("FAIL  %s.%s: %s" % (os.path.basename(test_file)[:-4], name, err))
    print("%d passed, %d failed" % (total - failed, failed))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
