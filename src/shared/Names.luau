--!strict
--[[
	Names — the one place that turns a player into text a human reads.

	WHY THIS IS A MODULE AND NOT JUST `plr.DisplayName`

	Usernames and display names do different jobs in this game and the
	difference matters:

	  * `Player.Name` (the username) is an IDENTITY. It is unique per account,
	    it never changes, and this codebase keys real state on it — open
	    positions in Trade, jail state and heat attribution in Heat, saved
	    profiles, the party roster. None of that may ever be keyed on a display
	    name, because display names are NOT unique: two people in the same
	    server can both be called "Jordan", and then they share a jail cell and
	    a portfolio.

	  * `Player.DisplayName` is a LABEL. It is what the person chose to be
	    called and it is what belongs on a banner, a card, a ticker or a phone.

	So the rule is: **key on the username, render the display name**, and do the
	conversion as late as possible — at the point the string is built for a
	human. That is what this module is for, and why every caller of it is a
	piece of UI copy rather than a lookup.

	`forUser` exists because most of this codebase passes names around as
	strings, not as Player objects — the arrest payload, the debrief's best and
	worst trade, the heat attribution, the streak board. Those carry the
	username, which is correct, and this resolves it for display at the end.

	If the player has left, the username is returned unchanged. A banner
	reading someone's username is a much better outcome than a banner reading
	"nil", and a departed player's display name is not recoverable without a
	web call this does not need to make.
]]

local Players = game:GetService("Players")

local Names = {}

-- The label for a player you already have in hand.
function Names.of(player: Player?): string
	if not player then return "" end
	local d = player.DisplayName
	if d ~= nil and d ~= "" then return d end
	return player.Name
end

--[[
	The label for a username. Falls back to the username itself when that
	player is not in this server — which is the right answer for a run summary
	naming someone who has since left, and for a party roster listing people
	who are still in the lobby place.
]]
function Names.forUser(username: string?): string
	if type(username) ~= "string" or username == "" then return "" end
	local plr = Players:FindFirstChild(username)
	if plr and plr:IsA("Player") then
		return Names.of(plr)
	end
	return username
end

-- Shorthand for the many places that want it shouted.
function Names.upperForUser(username: string?): string
	return string.upper(Names.forUser(username))
end

return Names
