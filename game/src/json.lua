-- minimal json shim so `json.decode` works if the engine provides one
if type(json) == "table" then return json end
local S = require "src.state"
json = setmetatable({}, {
  __index = function(_, k)
    if k == "decode" then return S.decodeJson end
    if k == "encode" then return S.encodeJson end
  end,
})
return json
