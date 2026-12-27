--!strict
--[[
	ActorCollision — the rigs walk through players, and stand on the floor.

	"The short people never collide with players" (HANDOFF_EVENTS_2 §4) was
	being done with CanCollide = false on every part of every rig. That does
	not hold: a Humanoid switches collision back on for its own torso parts
	(UpperTorso / LowerTorso) every step. The test suite caught it on the
	entourage, 2026-09-29 — three anchored bodyguards whose torsos were solid,
	i.e. three walls that follow you around. The interns and every SetPieces
	visitor had the same hole.

	A collision group is the only thing the Humanoid does not override:
	  BS_Actors  x  BS_Players  never collide
	  BS_Actors  x  BS_Actors   never collide (eight interns, one doorway)
	  BS_Actors  x  Default     collide — they still stand on the floor
	Player characters are put in BS_Players as they spawn, including parts
	added later (tools, accessories), by `setup`, which the server calls once.

	Server only: collision groups are registered by the server and replicate.
]]

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local ActorCollision = {}

ActorCollision.ACTORS = "BS_Actors"
ActorCollision.PLAYERS = "BS_Players"

local ready = false

local function register(name: string)
	local ok, isReg = pcall(function()
		return PhysicsService:IsCollisionGroupRegistered(name)
	end)
	if not (ok and isReg) then
		pcall(function()
			PhysicsService:RegisterCollisionGroup(name)
		end)
	end
end

local function tagModel(model: Instance, group: string)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then d.CollisionGroup = group end
	end
	model.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") then d.CollisionGroup = group end
	end)
end

function ActorCollision.setup()
	if ready or not RunService:IsServer() then return end
	ready = true
	register(ActorCollision.ACTORS)
	register(ActorCollision.PLAYERS)
	pcall(function()
		PhysicsService:CollisionGroupSetCollidable(ActorCollision.ACTORS, ActorCollision.PLAYERS, false)
		PhysicsService:CollisionGroupSetCollidable(ActorCollision.ACTORS, ActorCollision.ACTORS, false)
	end)

	local function onPlayer(plr: Player)
		if plr.Character then tagModel(plr.Character, ActorCollision.PLAYERS) end
		plr.CharacterAdded:Connect(function(char)
			tagModel(char, ActorCollision.PLAYERS)
		end)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, plr in ipairs(Players:GetPlayers()) do
		onPlayer(plr)
	end
end

-- Mark a rig (or any prop that must never block a player) as an actor.
function ActorCollision.actor(model: Instance)
	ActorCollision.setup()
	tagModel(model, ActorCollision.ACTORS)
end

return ActorCollision
