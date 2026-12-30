require 'torch'

-- Graphviz is used through its 'dot' program, which must be on the PATH.
-- (Upstream called the Graphviz libraries through the LuaJIT ffi.)

local isWindows = package.config:sub(1, 1) == '\\'
local nullDevice = isWindows and 'NUL' or '/dev/null'

local function quote(name)
   return '"' .. name .. '"'
end

-- os.execute returns a number in Lua 5.1 and true/nil in later versions
local function execute(cmd)
   local ok = os.execute(cmd)
   return ok == true or ok == 0
end

local dotOk
-- true if the 'dot' program of Graphviz can be run
function graph.graphvizInstalled()
   if dotOk == nil then
      dotOk = execute('dot -V > ' .. nullDevice .. ' 2>&1')
   end
   return dotOk
end

local function checkDot()
   if not graph.graphvizInstalled() then
      error("graphviz could not be run: install Graphviz and put its 'dot' program on the PATH.")
   end
end

local function tmpname()
   local name = os.tmpname()
   -- some Windows C libraries return a name in the root of the current drive
   if isWindows and name:sub(1, 1) == '\\' and name:sub(2, 2) ~= '\\' then
      name = (os.getenv('TEMP') or os.getenv('TMP') or '.') .. name
   end
   return name
end

-- Runs graphviz on the graph: algorithm is the layout engine, format the output type.
local function runDot(g, algorithm, format, outname)
   checkDot()
   local dotname = tmpname()
   local f = assert(io.open(dotname, 'w'))
   f:write(g:todot())
   f:close()
   local ok = execute('dot -K' .. algorithm .. ' -T' .. format .. ' -o ' .. quote(outname) .. ' ' .. quote(dotname))
   os.remove(dotname)
   assert(ok, "graphviz layout failed")
end

--[[ Lay out a graph and return the positions of the nodes.

Args:
* `g` - graph to lay out.
* `algorithm` - name of the graphviz algorithm to use. (default: "dot")

Returns:
* `torch.Tensor(n, 2)` containing the resulting positions of the nodes.
where `n` is the number of nodes in the graph.

Coordinates are in the interval [0, 1].

]]
function graph.graphvizLayout(g, algorithm)
   algorithm = algorithm or "dot"
   local nNodes = #g.nodes
   local outname = tmpname()
   runDot(g, algorithm, 'plain', outname)

   -- The plain format has a line "graph scale width height" and for each node a line
   -- "node name x y ..."; Graph:todot() names the nodes n1, n2, ...
   local positions = torch.zeros(nNodes, 2)
   local w, h
   for line in io.lines(outname) do
      local gw, gh = line:match('^graph%s+%S+%s+(%S+)%s+(%S+)')
      if gw then
         w, h = tonumber(gw), tonumber(gh)
      else
         local id, x, y = line:match('^node%s+n(%d+)%s+(%S+)%s+(%S+)')
         if id then
            assert(w and h and w > 0 and h > 0, "could not get the size of the graph")
            local xt, yt = tonumber(x) / w, tonumber(y) / h
            assert(xt >= 0 and xt <= 1, "bad x coordinate")
            assert(yt >= 0 and yt <= 1, "bad y coordinate")
            positions[tonumber(id)][1] = xt
            positions[tonumber(id)][2] = yt
         end
      end
   end
   os.remove(outname)
   return positions
end

-- Writes the graph to a file; the extension of fname gives the type (svg, dot, png, pdf ...).
function graph.graphvizFile(g, algorithm, fname)
   algorithm = algorithm or 'dot'
   local rendertype = fname:match('%.(%a+)$')
   assert(rendertype, "the file name needs an extension, such as .svg")
   runDot(g, algorithm, rendertype, fname)
end

--[[
Given a graph, dump an SVG and a dot file using graphviz.

Args:
* `g` - graph to display
* `title` - not used
* `fname` - a file name without an extension: the graph is saved as fname.svg and fname.dot.
Upstream showed the graph in a qt window when no name was given; that needs the qtsvg package
and qlua, which are tried here but are not part of Suravi.

Returns:
* `qs` - the window handle for the qt display (if no fname was given) or nil
]]
function graph.dot(g,title,fname)
   local qt_display = fname == nil
   if qt_display and not pcall(require, 'qtsvg') then
      error("graph.dot needs a file name (without extension): there is no qt display")
   end
   fname = fname or tmpname()
   local fnsvg = fname .. '.svg'
   local fndot = fname .. '.dot'
   graph.graphvizFile(g, 'dot', fnsvg)
   graph.graphvizFile(g, 'dot', fndot)
   if qt_display then
      local qs = qt.QSvgWidget(fnsvg)
      qs:show()
      os.remove(fnsvg)
      os.remove(fndot)
      return qs
   end
end
