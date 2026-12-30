from pathlib import Path
root=Path(__file__).parent
core=(root/'src/core.lua').read_text(encoding='utf-8')
runtime=(root/'src/runtime.lua').read_text(encoding='utf-8')
header='-- PS99 read-only inventory reporter. No gameplay remotes, purchases or item changes.\n'
(root/'tracker.lua').write_text(header+'local Core=(function()\n'+core+'\nend)()\n'+runtime,encoding='utf-8')
(root/'tracker-example.lua').write_text((root/'settings.example.lua').read_text(encoding='utf-8')+'\n'+(root/'tracker.lua').read_text(encoding='utf-8'),encoding='utf-8')
print('Built tracker.lua')
