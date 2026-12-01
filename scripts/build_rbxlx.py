#!/usr/bin/env python3
"""Builds a ready-to-open Roblox Studio XML Place file (VoltageCircle.rbxlx)
from the modular Luau sources in src/ so creators can double-click and press Play
in Roblox Studio immediately (with or without Rojo).
"""

from pathlib import Path
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "src"
OUT_FILE = ROOT / "VoltageCircle.rbxlx"


def cdata_safe(text: str) -> str:
    return text.replace("]]>", "]]]]><![CDATA[>")


def script_class_and_name(path: Path) -> tuple[str, str]:
    name = path.name
    if name.endswith(".server.luau"):
        return "Script", name[: -len(".server.luau")]
    if name.endswith(".client.luau"):
        return "LocalScript", name[: -len(".client.luau")]
    if name.endswith(".luau"):
        return "ModuleScript", name[: -len(".luau")]
    raise ValueError(f"Unsupported file: {path}")


def emit_script_xml(path: Path, referent_id: int, indent: str) -> str:
    cls, name = script_class_and_name(path)
    source = cdata_safe(path.read_text(encoding="utf-8"))
    lines = [
        f'{indent}<Item class="{cls}" referent="RBX{referent_id:04d}">',
        f"{indent}  <Properties>",
        f'{indent}    <string name="Name">{name}</string>',
        f'{indent}    <ProtectedString name="Source"><![CDATA[{source}]]></ProtectedString>',
        f"{indent}  </Properties>",
        f"{indent}</Item>",
    ]
    return "\n".join(lines)


def build_place() -> None:
    ref = 10
    shared_files = sorted((SRC / "ReplicatedStorage" / "Shared").glob("*.luau"))
    server_files = sorted((SRC / "ServerScriptService").glob("*.luau"))
    client_files = sorted((SRC / "StarterPlayer" / "StarterPlayerScripts").glob("*.luau"))

    shared_xml = []
    for f in shared_files:
        ref += 1
        shared_xml.append(emit_script_xml(f, ref, "        "))

    server_xml = []
    for f in server_files:
        ref += 1
        server_xml.append(emit_script_xml(f, ref, "      "))

    client_xml = []
    for f in client_files:
        ref += 1
        client_xml.append(emit_script_xml(f, ref, "        "))

    rbxlx = f"""<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">
  <External>null</External>
  <External>nil</External>
  <Item class="Workspace" referent="RBX0001">
    <Properties>
      <string name="Name">Workspace</string>
      <bool name="FilteringEnabled">true</bool>
    </Properties>
  </Item>
  <Item class="Lighting" referent="RBX0002">
    <Properties>
      <string name="Name">Lighting</string>
      <float name="ClockTime">0</float>
      <float name="Brightness">1.65</float>
      <bool name="GlobalShadows">true</bool>
    </Properties>
  </Item>
  <Item class="ReplicatedStorage" referent="RBX0003">
    <Properties>
      <string name="Name">ReplicatedStorage</string>
    </Properties>
    <Item class="Folder" referent="RBX0004">
      <Properties>
        <string name="Name">Shared</string>
      </Properties>
{chr(10).join(shared_xml)}
    </Item>
  </Item>
  <Item class="ServerScriptService" referent="RBX0005">
    <Properties>
      <string name="Name">ServerScriptService</string>
    </Properties>
{chr(10).join(server_xml)}
  </Item>
  <Item class="StarterPlayer" referent="RBX0006">
    <Properties>
      <string name="Name">StarterPlayer</string>
    </Properties>
    <Item class="StarterPlayerScripts" referent="RBX0007">
      <Properties>
        <string name="Name">StarterPlayerScripts</string>
      </Properties>
{chr(10).join(client_xml)}
    </Item>
  </Item>
</roblox>
"""

    # Validate XML well-formedness before writing
    ET.fromstring(rbxlx)
    OUT_FILE.write_text(rbxlx, encoding="utf-8")
    total = len(shared_files) + len(server_files) + len(client_files)
    print(f"Generated {OUT_FILE.name} ({OUT_FILE.stat().st_size} bytes, {total} embedded Luau scripts)")


if __name__ == "__main__":
    build_place()
