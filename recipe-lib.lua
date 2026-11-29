-- recipe-lib.lua : loads a recipe from a Lua table file and typesets it.
local M = {}
local data = {}
local notes = {}    -- footnote texts collected while the ingredients are typeset

---------------------------------------------------------------- helpers
local escmap = {
  ["\\"] = "\\textbackslash{}", ["&"] = "\\&", ["%"] = "\\%", ["$"] = "\\$",
  ["#"] = "\\#", ["_"] = "\\_", ["{"] = "\\{", ["}"] = "\\}",
  ["~"] = "\\textasciitilde{}", ["^"] = "\\textasciicircum{}",
}
local function esc(s) return (tostring(s):gsub("[\\&%%$#_{}~^]", escmap)) end

local function emit(s) tex.print(s) end

function M.load(path)
  local found = kpse.find_file(path, "tex") or path
  local f = io.open(found, "rb")
  if not f then error("recipe-lib: cannot open " .. path, 0) end
  local src = f:read("a"); f:close()
  local chunk, e = load(src, "@" .. found, "t", {})   -- sandboxed: no os/io
  if not chunk then error("recipe-lib: " .. e, 0) end
  data = chunk()
  notes = {}
  if type(data) ~= "table" then error("recipe-lib: " .. path .. " must return a table", 0) end
end

function M.has(field) return data[field] ~= nil and data[field] ~= "" end

function M.title()  if data.title  then emit(esc(data.title))  end end
local upper = (unicode and unicode.utf8 and unicode.utf8.upper) or string.upper
function M.source(caps)
  if data.source then emit(esc(caps and upper(data.source) or data.source)) end
end
function M.intro()  if data.intro  then emit(esc(data.intro))  end end

function M.times()
  local lines = {}
  for _, t in ipairs(data.times or {}) do
    lines[#lines+1] = ("\\recipetime{%s}{%s}"):format(esc(t[1]), esc(t[2]))
  end
  if data.serves then
    lines[#lines+1] = ("\\recipetime{%s}{%s}"):format(esc(data.serves_label or "Serves"), esc(data.serves))
  end
  for i, line in ipairs(lines) do
    emit(i < #lines and (line .. "\\\\") or line)   -- "\\" = TeX line break
  end
end

function M.ingredients()
  emit("\\begin{recipeingredients}")
  for i, it in ipairs(data.ingredients or {}) do
    local line
    if type(it) == "string" then
      line = "\\recipeitem{" .. esc(it) .. "}"
    elseif it.heading then
      if i > 1 then emit("\\par\\addvspace{0.9em}") end   -- air above every group but the first
      line = "\\recipeheading{" .. esc(it.heading) .. "}"
    else
      if it.qty then
        line = "\\recipeitemq{" .. esc(it.qty) .. "}{" .. esc(it.name or "") .. "}"
      else
        line = "\\recipeitem{" .. esc(it.name or "") .. "}"
      end
      if it.note then line = line .. "\\recipenote{" .. esc(it.note) .. "}" end
      if it.foot then
        notes[#notes+1] = it.foot            -- text is typeset later, at the page bottom
        line = line .. ("\\footnotemark[%d]"):format(#notes)
      end
    end
    emit(line)
  end
  emit("\\end{recipeingredients}")
end

function M.steps()
  emit("\\begin{recipesteps}")
  for _, st in ipairs(data.steps or {}) do emit("\\item " .. esc(st)) end
  emit("\\end{recipesteps}")
end

function M.footnotes()
  for i, text in ipairs(notes) do
    emit(("\\footnotetext[%d]{%s}"):format(i, esc(text)))
  end
  notes = {}
end

function M.notes()
  if not data.notes then return end
  emit("\\begin{recipenotes}")
  for _, n in ipairs(data.notes) do emit("\\item " .. esc(n)) end
  emit("\\end{recipenotes}")
end

return M
