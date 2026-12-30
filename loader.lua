-- Configure getgenv().DuyDuyTrackerConfig first. Never put writeToken in GitHub.
assert(type(getgenv().DuyDuyTrackerConfig)=="table","DuyDuyTrackerConfig is missing")
return loadstring(game:HttpGet("https://raw.githubusercontent.com/duyvip342/ps99-tracker/main/tracker.lua?t="..os.time()))()
