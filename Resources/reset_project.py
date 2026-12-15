# Saves, closes and reopens the current Resolve project (same timeline and page).
# Prints "OK" or an error message. Run with Resolve's own Python.
import os, sys
API = "/Library/Application Support/Blackmagic Design/DaVinci Resolve/Developer/Scripting"
os.environ["RESOLVE_SCRIPT_API"] = API
os.environ["RESOLVE_SCRIPT_LIB"] = "/Applications/DaVinci Resolve/DaVinci Resolve.app/Contents/Libraries/Fusion/fusionscript.so"
sys.path.append(API + "/Modules")
import DaVinciResolveScript as dvr

def main():
    r = dvr.scriptapp("Resolve")
    if not r: return "Resolve does not answer (Preferences > System > General > External scripting)"
    pm = r.GetProjectManager(); p = pm.GetCurrentProject()
    if not p: return "No project is open"
    if len(sys.argv) > 1 and sys.argv[1] == "save":
        return "OK" if pm.SaveProject() else "The project did not save"
    name = p.GetName(); tl = p.GetCurrentTimeline(); tn = tl.GetName() if tl else None
    page = r.GetCurrentPage()
    pm.SaveProject()
    if not pm.CloseProject(p): return "The project did not close"
    p2 = pm.LoadProject(name)
    if not p2: return "The project did not reopen: " + name
    if tn:
        for i in range(1, p2.GetTimelineCount() + 1):
            t = p2.GetTimelineByIndex(i)
            if t.GetName() == tn:
                p2.SetCurrentTimeline(t); break
    if page: r.OpenPage(page)
    return "OK"

print(main())
