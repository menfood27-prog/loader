-- Paste this into the Jnkie dashboard as Original Code after configuring the service.
-- Jnkie runs this only after its own protected loader authenticates the submitted key.
-- The GitHub scripts themselves are public and can also be accessed directly.
local env = getgenv()
local key = rawget(env, "SCRIPT_KEY")
if type(key) == "string" and key ~= "" then env.PHONEIXE_BOOTSTRAP_KEY = key end
local url = "https://raw.githubusercontent.com/menfood27-prog/loader/main/loader.lua"
local source = game:HttpGet(url)
assert(type(source) == "string" and #source > 0, "Phoneixe loader download failed")
local chunk, err = loadstring(source, "@PhoneixeLoader")
assert(chunk, err)
return chunk()
