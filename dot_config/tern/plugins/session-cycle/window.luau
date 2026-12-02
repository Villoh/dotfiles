-- shortcut: cycles every listed session, remote hosts' included; filter by `host` if that gets in the way.
local function step(cx, delta)
	local list = cx.sessions:list()
	local n = #list
	if n < 2 then
		return
	end
	local cur = 1
	for i, s in ipairs(list) do
		if s.current then
			cur = i
			break
		end
	end
	cx.sessions:switch(list[(cur - 1 + delta) % n + 1].id)
end

tern.command({
	id = "next",
	title = "Next session",
	run = function(cx)
		step(cx, 1)
	end,
})

tern.command({
	id = "previous",
	title = "Previous session",
	run = function(cx)
		step(cx, -1)
	end,
})
