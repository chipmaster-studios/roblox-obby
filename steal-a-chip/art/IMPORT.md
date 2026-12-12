# Import the Steal a Chip meshes

## Studio import

1. Open the **Steal a Chip** place in Roblox Studio. From **File → Import**, select the six FBXs in `steal-a-chip/art/models/`. This opens the Importer queue.
2. For each FBX, open its preview. Set **Scale Unit** to **Studs** and leave **Merge Meshes** off to keep one MeshPart per material. Leave the orientation at the file default and check that the chip faces upward. Compare against the dimensions in [CHIP-SPECS.md](CHIP-SPECS.md).
3. Choose the experience owner in the **Creator** column so the place has access to the mesh assets. Enable uploading and insertion into Workspace if the importer exposes those options. Click **Import**.
4. In Explorer, expand the imported Model and select each MeshPart. Copy the numeric portion of its **MeshId** from Properties. The queue's **Copy asset ID** command on the parent Model gives its Model ID. The game needs the child MeshPart IDs.
5. Match the FBX file to the corresponding key in `ReplicatedStorage/ChipConfig.lua`.

| FBX | MeshIds key | MeshPart names |
| --- | --- | --- |
| `common.fbx` | `Common` | Shell, Contacts, Inlay, Glow |
| `rare.fbx` | `Rare` | Shell, Contacts, Inlay, Glow |
| `epic.fbx` | `Epic` | Shell, Contacts, Inlay, Glow |
| `legendary.fbx` | `Legendary` | Shell, Contacts, Inlay, Glow |
| `server_rack_pedestal.fbx` | `Pedestal` | Shell, Trim, Inlay, Glow, AmberLED, GreenLED |
| `foundry_frame.fbx` | `FoundryFrame` | Shell, Trim, Inlay, Marking, Glow |

[Roblox Creator Hub Importer guide](https://create.roblox.com/docs/studio/importer)

## Copy the material-separated skin into ChipConfig

Select one newly imported, upright Model in Explorer. Leave it unrotated. Open **View → Command Bar** and run the snippet below. Set `key` to the matching table key first. It prints the full entry in **Output**, using each child's mesh ID, size and placement relative to the authored origin.

```lua
local key = "Common"
local model = assert(game:GetService("Selection"):Get()[1], "Select the imported model")
local shell = assert(model:FindFirstChild("Shell"), "Expected a Shell MeshPart")
local fixture = key == "Pedestal" or key == "FoundryFrame"
local shellBottom = shell.Position.Y - shell.Size.Y / 2
local origin = CFrame.new(shell.Position.X, shellBottom + (fixture and 0 or 0.22), shell.Position.Z)

local function vec(v)
    return ("%.6f, %.6f, %.6f"):format(v.X, v.Y, v.Z)
end

print(key .. " = {")
for _, mesh in ipairs(model:GetChildren()) do
    if mesh:IsA("MeshPart") then
        local id = assert(mesh.MeshId:match("%d+$"), mesh.Name .. " needs an uploaded MeshId")
        local offset = origin:ToObjectSpace(mesh.CFrame)
        local values = { offset:GetComponents() }
        for index, value in ipairs(values) do
            values[index] = ("%.6f"):format(value)
        end
        print(("    %s = { Id = %s, Size = Vector3.new(%s), Offset = CFrame.new(%s) },")
            :format(mesh.Name, id, vec(mesh.Size), table.concat(values, ", ")))
    end
end
print("},")
```

Replace the corresponding `Common = nil,` line (or whichever key you imported) in `ChipConfig.MeshIds` with the printed entry. Repeat for each asset. Delete the temporary imported Models from Workspace after recording their entries. Start a local play session to check proportions, orientation, rarity glow, and prompt placement. The server applies colors and Neon to the named material meshes and uses Parts if an entry is unset or the configured mesh fails to load.

For a single combined mesh, enable **Merge Meshes**, then set the key directly to the numeric MeshId, for example `Common = 123456789,`. The runtime aligns this mesh by its bounds and applies a single shell material.
