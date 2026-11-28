-- Run: nvim --headless -u NONE -l tests/layout.lua
local api = vim.api
vim.opt.runtimepath:prepend(vim.fn.getcwd())
package.preload['image.utils.term'] = function()
  return {get_size=function() return {cell_width=10,cell_height=20} end}
end
package.preload.image = function()
  return {from_file=function(path) return {id='layout',global_state={images={}},original_path=path,
    clear=function() end,render=function() end} end}
end
local md = require('mdview')
local path = vim.fn.tempname() .. '.css'
local function check()
  vim.fn.writefile({'html,body {margin:0;padding:0;background:black}',
    '.markdown-body {max-width:120px;margin:0 auto}',
    'p {margin:0;height:32px;background:red;color:red}'},path)
  api.nvim_buf_set_lines(0,0,-1,false,{'sample'})
  md.setup({stylesheet=path,raw=false})
  for _,bad in ipairs({'4','0 0 -4 0','0 0 4px 4','0 0 4 4;','0 0 4 4 0'}) do
    assert(not pcall(md.setup,{margin=bad}), 'accepted invalid margin: '..bad)
  end
  for _,case in ipairs({{'replace',false},{'replace',true},{'split',true}}) do
    md.setup({margin='16 40 24 8',center=case[2]})
    md.open(case[1])
    local s = md.status()
    assert(vim.wait(5000,function() return s.frame or s.error end) and not s.error,s.error or 'frame timeout')
    local f = s.frame
    local x = case[2] and math.floor((f.width-120-40-8)/2)+8 or 8
    local red = vim.system({'magick',s.frame_path,'-fuzz','0%','-fill','white','-opaque','red',
      '-fill','black','+opaque','white','-format','%@','info:'},{text=true}):wait()
    assert(red.code==0,red.stderr)
    local bounds = ('120x32+%d+%d'):format(x,16-f.y)
    assert(red.stdout==bounds,red.stdout..' expected '..bounds)
    assert(s.document_height==16+32+24,'bottom margin not included: '..s.document_height)
    md.close()
  end
  -- Measure the H1 underline in the actual stock stylesheet with theme overrides.
  api.nvim_buf_set_lines(0,0,-1,false,{'# Reading column'})
  md.setup({stylesheet=vim.fn.getcwd()..'/styles/markdown.css',theme='nvim',
    center=true,margin='20 20 20 20'})
  for _,mode in ipairs({'replace','split'}) do
    md.open(mode)
    local s = md.status()
    assert(vim.wait(5000,function() return s.frame or s.error end) and not s.error,s.error or 'frame timeout')
    local w = s.frame.width
    local width = math.min(720,w-40)
    local mask = vim.system({'magick',s.frame_path,'-fill','white','-opaque',s.palette.border,
      '-fill','black','+opaque','white','-format','%@','info:'},{text=true}):wait()
    local span,x = mask.stdout:match('^(%d+)x%d+%+(%d+)%+')
    assert(tonumber(span)==width and tonumber(x)==math.floor((w-width)/2),
      ('%s: heading bounds %s in %d px pane'):format(mode,mask.stdout,w))
    md.close()
  end
end
local ok,err=xpcall(check,debug.traceback)
md.close(); vim.fn.delete(path)
if not ok then error(err) end
print('PASS: asymmetric margins and centered/left document bounds in native reader/split frames')
