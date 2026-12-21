--!strict
-- Requires the client module the way a plugin or the command bar does in edit mode,
-- where the game isn't running and nothing has set up the async library yet.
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

local requireCalls = 0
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
local globals = {}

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
		requireCalls += 1
		return fakeLib
	end,
	_G = globals,
}

local client = luau.load(clientCode, {
	debugName = "Client",
	environment = environment,
})()

assert(requireCalls == 0, "requiring the module loaded the async library")

-- Something like the roblox-ts runtime sets up the library after the module was required
globals[script] = { Promise = fakeLib }

local value = client[callPath].Call()
assert(value == expected, `Call returned {value}, expected {expected}`)
assert(rejected ~= nil and string.find(rejected, "called when game is not running", 1, true), "Call didn't reject")
