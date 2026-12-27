-- Edit-mode resync from the localhost syncserve.py. Updates only stale files,
-- creates missing ones, restores HttpEnabled afterwards.
--
-- Compares CONTENT (CR-stripped), not byte counts (2026-09-30): an edit that
-- keeps a file's length — a 3.0 -> 3.8, a renamed local — has the same count
-- and was silently skipped. It fetches every file; on localhost that is ~1 s.
local HS = game:GetService("HttpService")
local was = HS.HttpEnabled
HS.HttpEnabled = true
local ok, res = pcall(function()
	local list = HS:JSONDecode(HS:GetAsync("http://127.0.0.1:8777/manifest", true))
	local changed, created, same = {}, {}, 0
	for _, e in ipairs(list) do
		local segs = string.split(e.inst, ".")
		local node = game:GetService(segs[1])
		for i = 2, #segs - 1 do
			local nxt = node:FindFirstChild(segs[i])
			if not nxt then
				nxt = Instance.new("Folder")
				nxt.Name = segs[i]
				nxt.Parent = node
			end
			node = nxt
		end
		local leaf = node:FindFirstChild(segs[#segs])
		if leaf and leaf.ClassName ~= e.cls then
			error("class mismatch at " .. e.inst .. ": " .. leaf.ClassName .. " vs " .. e.cls)
		end
		local src = HS:GetAsync("http://127.0.0.1:8777/file?p=" .. HS:UrlEncode(e.file), true)
		assert(#src == e.bytes, "short read " .. e.file)
		src = src:gsub("\r", "")
		if leaf and leaf.Source:gsub("\r", "") == src then
			same += 1
		else
			if not leaf then
				leaf = Instance.new(e.cls)
				leaf.Name = segs[#segs]
				leaf.Parent = node
				table.insert(created, e.inst)
			else
				table.insert(changed, e.inst)
			end
			-- 2026-10-04 (L1a): `.Source =` refuses 200000+ characters
			-- (Config.luau passed it at 202099); ScriptEditorService does not.
			if #src >= 200000 then
				game:GetService("ScriptEditorService"):UpdateSourceAsync(leaf, function() return src end)
			else
				leaf.Source = src
			end
		end
	end
	return string.format("same=%d changed=[%s] created=[%s]", same,
		table.concat(changed, ", "), table.concat(created, ", "))
end)
HS.HttpEnabled = was
if not ok then error(res) end
return res
