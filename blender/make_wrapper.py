"""Writes the small Godot scene (models/demons/<name>.tscn) that wraps a .glb:
root Node3D with demon_model.gd, a soft shadow blob and the glb instance."""
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def write(name, node_name, impact, shadow_radius, walk_ref=3.0, lift=0.0, extra=""):
    path = os.path.join(ROOT, "models", "demons", name + ".tscn")
    lift_line = "transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, %s, 0)\n" % lift if lift else ""
    text = f'''[gd_scene format=3]

[ext_resource type="Script" path="res://models/demons/demon_model.gd" id="1_script"]
[ext_resource type="PackedScene" path="res://assets/models/{name}.glb" id="2_glb"]

[sub_resource type="StandardMaterial3D" id="shadow_mat"]
transparency = 1
shading_mode = 0
albedo_color = Color(0, 0, 0, 0.4)

[sub_resource type="CylinderMesh" id="shadow_mesh"]
top_radius = {shadow_radius}
bottom_radius = {shadow_radius}
height = 0.01
radial_segments = 24
rings = 1

[node name="{node_name}" type="Node3D"]
script = ExtResource("1_script")
walk_reference_speed = {walk_ref}
attack_impact_time = {impact}

[node name="ShadowBlob" type="MeshInstance3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0.03, 0)
cast_shadow = 0
mesh = SubResource("shadow_mesh")
surface_material_override/0 = SubResource("shadow_mat")

[node name="Mesh" parent="." instance=ExtResource("2_glb")]
{lift_line}{extra}'''
    with open(path, "w", newline="\n") as f:
        f.write(text)
    print("wrote", path)


if __name__ == "__main__":
    write(*sys.argv[1:3], float(sys.argv[3]), float(sys.argv[4]))
