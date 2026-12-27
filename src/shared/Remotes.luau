--!strict
--[[
	Remote bootstrap. The server creates the folder and instances; the client
	waits for them. Everything funnels through here so no other module hardcodes
	a path.

	Events are one-way fire-and-forget. Functions are request/response and are
	used only where the caller genuinely cannot continue without an answer
	(joining a lobby by code, listing public lobbies, buying an item). Keep that
	list short — a yielding RemoteFunction blocks the caller and a malicious
	client can hold the invocation open.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local EVENTS = {
	-- ── market ──
	"MarketTick",      -- S->all   batched prices at MARKET_BROADCAST_HZ
	"MarketInit",      -- S->one   full state on join
	"MarketEvent",     -- S->all   random event telegraph / land / end
	"MarketPhase",     -- S->all   the named market-wide trend phase changed

	-- ── trading ──
	"TradeRequest",    -- C->S     open / close / closeAll / startRun
	"TradeResult",     -- S->one   opened / closed / error / state

	-- ── run ──
	"PhaseChanged",    -- S->all   the only phase authority speaking
	"RunSummary",      -- S->all   the collapse breakdown
	"Payday",          -- S->one   V8: this player's end-of-run paycheck sheet

	-- ── information ──
	"NewsPost",        -- S->all   phone feed + TV lower third
	"SetPiece",        -- S->all   the TV cuts to a broadcast, and back

	-- ── heat & arrest ──
	"HeatChanged",     -- S->all   meter value + per-player attribution
	"ArrestEvent",     -- S->all   ding / doors / walk / cuff / jail / release

	-- ── shop ──
	"ShopRequest",     -- C->S     buy / use
	"ShopUpdate",      -- S->all   inventory + "who bought the pump kit" (Q-B)

	-- ── party / matchmaking ──
	"PartyRequest",    -- C->S     create / leave / ready / difficulty / start / solo
	"PartyUpdate",     -- S->one   lobby state for this player
	"LaunchRun",       -- S->one   teleport now, or start locally in fallback

	-- ── furniture ──
	"ChairSpin",       -- C->S     the occupant dragged the chair round with the mouse

	-- ── interactables ──
	"InteractRequest", -- C->S     use a prop
	"InteractEffect",  -- S->all   play the visible result on every client

	"PhoneCall",       -- S->one   a desk-phone call card: caller, lines, options
	"PhoneCallReply",  -- C->S     the option the player picked

	-- ── persistence ──
	"ProfileSync",     -- S->one   persistent Cash, cosmetics, run history

	-- ── stunts ──
	"StuntRequest",    -- C->S     hello / fire { line = 1..6 for the PA }
	"StuntEvent",      -- S->one   chip state, a refusal; S->all the PA banner, the tip line, clear

	-- ── developer tooling (authorised per request by DevPanel) ──
	"DevEvent",        -- S->one   "you are a dev", test progress, action log lines

	-- ── robux (Services/Purchases.luau) ──
	"PurchaseUpdate",  -- S->one   a purchase landed / the prompt closed; carries owned passes

	-- ── analytics (Services/Analytics.luau) ── S3
	"ClientTelemetry", -- C->S     client errors + menu/tutorial onboarding steps (validated, rate-limited)
}

local FUNCTIONS = {
	"PartyQuery",      -- C->S     browse public lobbies / join by code
	"ShopPurchase",    -- C->S     buy, and tell me immediately if it failed
	"DevRequest",      -- C->S     dev panel: list actions / run one / run tests (DevPanel authorises)
	"PurchaseQuery",   -- C->S     which passes do I own / which snack button did I press
}

local Remotes = {}
local folder: Folder

if RunService:IsServer() then
	folder = ReplicatedStorage:FindFirstChild("Remotes") :: Folder
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Remotes"
		folder.Parent = ReplicatedStorage
	end
	for _, n in ipairs(EVENTS) do
		if not folder:FindFirstChild(n) then
			local r = Instance.new("RemoteEvent")
			r.Name = n
			r.Parent = folder
		end
	end
	for _, n in ipairs(FUNCTIONS) do
		if not folder:FindFirstChild(n) then
			local r = Instance.new("RemoteFunction")
			r.Name = n
			r.Parent = folder
		end
	end
else
	folder = ReplicatedStorage:WaitForChild("Remotes") :: Folder
end

function Remotes.get(name: string): RemoteEvent
	return folder:WaitForChild(name) :: RemoteEvent
end

function Remotes.fn(name: string): RemoteFunction
	return folder:WaitForChild(name) :: RemoteFunction
end

return Remotes
