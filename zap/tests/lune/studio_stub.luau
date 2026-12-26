--!strict
-- Requires the client module the way a plugin or a story does in edit mode,
-- where the game isn't running, and calls a function on the Studio stub.
local luau = require("@lune/luau")
local process = require("@lune/process")
local clientCode, callPath, expected = process.args[1], process.args[2], process.args[3]

local runService = {
	IsRunning = function()
		return false
	end,
	IsServer = function()
		return false
	end,
	IsClient = function()
		return true
	end,
}

local rejected: string? = nil
local fakeLib = {
	reject = function(message: string)
		rejected = message
		return "rejected promise"
	end,
	new = function(callback: () -> ())
		local ok, message = pcall(callback)
		assert(not ok, "the future should error")
		rejected = message
		return "errored future"
	end,
}

local script = {}
-- The roblox-ts runtime sets this up before it requires the module
local globals = { [script] = { Promise = fakeLib } }

local environment = {
	game = {
		GetService = function(_, name: string)
			if name == "RunService" then
				return runService
			end
			return {}
		end,
	},
	script = script,
	CFrame = { Angles = function() end },
	require = function()
		return fakeLib
	end,
	_G = globals,
}

local client = luau.load(clientCode, {
	debugName = "Client",
	environment = environment,
})()

local value = client[callPath].Call()
assert(value == expected, `Call returned {value}, expected {expected}`)
assert(rejected ~= nil and string.find(rejected, "called when game is not running", 1, true), "Call didn't reject")
