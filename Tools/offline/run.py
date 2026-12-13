"""Runs an offline tool with Python's lupa (Lua 5.1) instead of lua5.1, for
PCs without it (Windows). From the repo root:

    python -I Tools/offline/run.py Tools/offline/check.lua
    python -I Tools/offline/run.py Tools/offline/export.lua > profiles.json

Needs lupa (pip install lupa). The tools start a run of their own per client
through CINE_LUA, which this sets to itself, so no lua5.1 is ever looked for.
(Never a lua5.1 shim on PATH instead: Windows asks what to open it with.)

A run past 3 GB of memory stops itself with exit code 3 (one grew to 16 GB and
froze the PC, 2026-12-03). Per run: a tool's own child runs each have theirs.
CINE_MAX_GB=<n> sets another limit, CINE_PEAK=<file> adds each run's most to it.
"""
import os
import sys
import threading
import time

import lupa.lua51 as lua51


MAX_GB = float(os.environ.get("CINE_MAX_GB") or 3)


def memory_reader():
    """A function giving this process's memory in bytes (what it asked for, so
    it counts when Windows moves it out of RAM), or None where it can't tell."""
    if sys.platform == "win32":
        import ctypes
        from ctypes import wintypes

        class Counters(ctypes.Structure):
            _fields_ = [("cb", wintypes.DWORD), ("faults", wintypes.DWORD)] + [
                (n, ctypes.c_size_t) for n in ("peakset", "set", "a", "b", "c", "d", "private", "peakprivate")]
        k32 = ctypes.WinDLL("kernel32")
        k32.GetCurrentProcess.restype = wintypes.HANDLE
        get = k32.K32GetProcessMemoryInfo
        get.argtypes = [wintypes.HANDLE, ctypes.c_void_p, wintypes.DWORD]
        me, c = k32.GetCurrentProcess(), Counters()
        c.cb = ctypes.sizeof(c)
        return lambda: c.private if get(me, ctypes.byref(c), c.cb) else 0
    if os.path.exists("/proc/self/statm"):
        page = os.sysconf("SC_PAGE_SIZE")

        def resident():
            with open("/proc/self/statm") as f:
                return int(f.read().split()[1]) * page
        return resident
    return None


def watch_memory():
    """Looks four times a second from its own thread (Lua runs without Python's
    lock), and ends the process there: an error raised in Lua would be caught
    by the addon's own pcalls and the run would go on."""
    used = memory_reader()
    if not used:
        return None
    peak_file = os.environ.get("CINE_PEAK")
    peak = [0]

    def note():
        if peak_file:
            with open(peak_file, "a", encoding="utf-8") as f:
                f.write("%d MB\t%s\n" % (peak[0] >> 20, " ".join(sys.argv[1:])))

    def look():
        while True:
            now = used()
            peak[0] = max(peak[0], now)
            if now > MAX_GB * 2 ** 30:
                note()
                # (Both: some callers read only one.)
                text = "problem\tstopped: past %g GB of memory (Tools/offline/run.py): %s\n" % (
                    MAX_GB, " ".join(sys.argv[1:]))
                for fd in (1, 2):
                    try:
                        os.write(fd, text.encode("utf-8", "replace"))
                    except OSError:
                        pass
                os._exit(3)
            time.sleep(0.25)
    threading.Thread(target=look, daemon=True).start()
    if peak_file:
        return note
    return None


def main():
    if len(sys.argv) < 2:
        sys.exit("usage: python -I Tools/offline/run.py <script.lua> [args...]")
    # (Quoted only where there's a space: cmd.exe strips a command's first
    # and last quotes, which breaks two quoted paths in a row.)
    def arg(path):
        return '"%s"' % path if " " in path else path
    script = os.path.relpath(os.path.abspath(__file__)).replace("\\", "/")
    os.environ["CINE_LUA"] = "%s -I %s" % (arg(sys.executable), arg(script))
    peak = watch_memory()
    lua = lua51.LuaRuntime(unpack_returned_tuples=True)
    args = {i: a for i, a in enumerate(sys.argv[1:])}
    lua.globals().arg = lua.table_from(args)
    # (A fine clock for load.lua's load cost: Lua 5.1's os.clock counts whole
    # ms on Windows, and most files load in less.)
    lua.globals().CINE_CLOCK = time.perf_counter
    chunk = lua.eval("function(path) return assert(loadfile(path)) end")(sys.argv[1])
    if peak:
        # (Lua's os.exit ends the process without Python's own clean-up.)
        import atexit
        atexit.register(peak)
        lua.eval("function(note) local exit = os.exit; os.exit = function(...) note(); return exit(...) end end")(peak)
    flush = reach(lua)
    try:
        chunk(*sys.argv[2:])
    finally:
        if flush:
            flush()


# (Tools/reach.py: which of the addon's functions a run calls, so it can name
# the matrices a commit's changed lines reach. Off unless
# CINE_REACH_DIR is set; a call hook, so a run takes longer while it records.)
REACH_LUA = r"""
function(out)
    local getinfo, sethook, find, sub = debug.getinfo, debug.sethook, string.find, string.sub
    local seen = {}
    local function hook()
        local i = getinfo(2, "S")
        local s = i.source
        if s and sub(s, 1, 1) == "@" then
            local fns = seen[s]
            if not fns then fns = {}; seen[s] = fns end
            fns[i.linedefined] = i.lastlinedefined
        end
    end
    sethook(hook, "c")
    -- (A hook is per coroutine in Lua 5.1: each new one gets it too.)
    local create, wrap, resume = coroutine.create, coroutine.wrap, coroutine.resume
    coroutine.create = function(f)
        local co = create(f)
        sethook(co, hook, "c")
        return co
    end
    coroutine.wrap = function(f)
        local co = coroutine.create(f)
        return function(...)
            local r = { resume(co, ...) }
            if not r[1] then error(r[2], 2) end
            return unpack(r, 2)
        end
    end
    local function flush()
        sethook()
        local f = io.open(out, "a")
        if not f then return end
        for s, fns in pairs(seen) do
            local path = sub(s, 2):gsub("\\", "/"):gsub("^%./", "")
            if not find(path, "^Tools/") then
                for a, b in pairs(fns) do f:write(path, "\t", a, "\t", b, "\n") end
            end
        end
        f:close()
    end
    local exit = os.exit
    os.exit = function(...) flush(); return exit(...) end
    return flush
end
"""


def reach(lua):
    into = os.environ.get("CINE_REACH_DIR")
    if not into:
        return None
    # (One file per run, named by the test it's part of: a test's own child
    # runs (CINE_LUA) inherit CINE_REACH_RUN and count as that test's. Its
    # first line is the code folder, so the hook reads only the new code's.)
    run = os.environ.get("CINE_REACH_RUN")
    if not run:
        run = " ".join(a.replace("\\", "/") for a in sys.argv[1:])
        os.environ["CINE_REACH_RUN"] = run
    import hashlib
    tag = hashlib.sha1(run.encode("utf-8")).hexdigest()[:16]
    os.makedirs(into, exist_ok=True)
    out = os.path.join(into, "%s.%d.txt" % (tag, os.getpid())).replace("\\", "/")
    with open(out, "w", encoding="utf-8") as f:
        f.write(os.getcwd() + "\n")
    return lua.eval(REACH_LUA)(out)


if __name__ == "__main__":
    main()
