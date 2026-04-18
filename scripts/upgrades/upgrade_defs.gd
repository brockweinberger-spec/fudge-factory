extends RefCounted
class_name UpgradeDefs

# Central authored data for the upgrade tree.
# This file is intentionally data-first and easy to hand-edit.
# Nodes are authored on a 42 x 23 grid using "X-Y" text coords like "22-J".
# - X is 1-based
# - Y is A-based

const GRID_WIDTH: int = 42
const GRID_HEIGHT: int = 23

# Default placeholder node colors for the first pass.
# Individual nodes can override these per-state in their "ui" dictionary.
const DEFAULT_COLOR_LOCKED: Color = Color(0.45, 0.45, 0.45, 1.0)
const DEFAULT_COLOR_READY: Color = Color(0.30, 0.75, 0.35, 1.0)
const DEFAULT_COLOR_UNLOCKED: Color = Color(0.95, 0.55, 0.20, 1.0)

# Temporary sample data so the registry/validator has a real graph to parse.
# Replace these with your real upgrade nodes as the tree is authored.
const NODE_DEFS := [
	{
		"id": "starter_root",
		"title": "Starter Root",
		"desc": "Temporary sample root node for registry validation.",
		"grid": "22-J",
		"max_unlocks": 1,
		"costs": {},
		"prereqs": [],
		"effects": [],
		"ui": {
			"color_locked": null,
			"color_ready": null,
			"color_unlocked": null,
		},
	},
	{
		"id": "crumb_path_1",
		"title": "Crumb Path I",
		"desc": "Temporary sample child node.",
		"grid": "18-J",
		"max_unlocks": 1,
		"costs": {
			"cash_cents": 25,
			"cheese_crumbs": 2,
		},
		"prereqs": [
			{ "from": "starter_root", "mode": "optional" },
		],
		"effects": [],
		"ui": {
			"color_locked": null,
			"color_ready": null,
			"color_unlocked": null,
		},
	},
	{
		"id": "bone_path_1",
		"title": "Bone Path I",
		"desc": "Temporary sample child node.",
		"grid": "26-J",
		"max_unlocks": 1,
		"costs": {
			"cash_cents": 25,
		},
		"prereqs": [
			{ "from": "starter_root", "mode": "optional" },
		],
		"effects": [],
		"ui": {
			"color_locked": null,
			"color_ready": null,
			"color_unlocked": null,
		},
	},
	{
		"id": "branch_join_1",
		"title": "Branch Join I",
		"desc": "Temporary sample optional-group node.",
		"grid": "22-F",
		"max_unlocks": 1,
		"costs": {
			"cash_cents": 75,
			"cheese_crumbs": 3,
		},
		"prereqs": [
			{ "from": "crumb_path_1", "mode": "optional" },
			{ "from": "bone_path_1", "mode": "optional" },
		],
		"effects": [],
		"ui": {
			"color_locked": null,
			"color_ready": null,
			"color_unlocked": null,
		},
	},
	{
		"id": "GridLayoutTest1",
		"title": "GridLayoutTest1",
		"desc": "GridLayoutTest1",
		"grid": "1-A",
		"max_unlocks": 2,
		"costs": {
			"cash_cents": 75,
			"cheese_crumbs": 3,
		},
		"prereqs": [
		],
		"effects": [],
		"ui": {
			"color_locked": null,
			"color_ready": null,
			"color_unlocked": null,
		},
	},
	{
		"id": "GridLayoutTest2",
		"title": "GridLayoutTest2",
		"desc": "GridLayoutTest2",
		"grid": "1-B",
		"max_unlocks": 2,
		"costs": {
			"cash_cents": 75,
			"cheese_crumbs": 3,
		},
		"prereqs": [
		],
		"effects": [],
		"ui": {
			"color_locked": null,
			"color_ready": null,
			"color_unlocked": null,
		},
	},
	{
		"id": "GridLayoutTest3",
		"title": "GridLayoutTest3",
		"desc": "GridLayoutTest3",
		"grid": "2-A",
		"max_unlocks": 2,
		"costs": {
			"cash_cents": 75,
			"cheese_crumbs": 3,
		},
		"prereqs": [
		],
		"effects": [],
		"ui": {
			"color_locked": null,
			"color_ready": null,
			"color_unlocked": null,
		},
	},
		{
		"id": "GridLayoutTest4",
		"title": "GridLayoutTest4",
		"desc": "GridLayoutTest4",
		"grid": "3-A",
		"max_unlocks": 2,
		"costs": {
			"cash_cents": 75,
			"cheese_crumbs": 3,
		},
		"prereqs": [
		],
		"effects": [],
		"ui": {
			"color_locked": null,
			"color_ready": null,
			"color_unlocked": null,
		},
	},
	{
		"id": "GridLayoutTest5",
		"title": "GridLayoutTest5",
		"desc": "GridLayoutTest5",
		"grid": "21-A",
		"max_unlocks": 1,
		"costs": {
			"cash_cents": 25,
			"cheese_crumbs": 2,
		},
		"prereqs": [
		],
		"effects": [],
		"ui": {
			"color_locked": null,
			"color_ready": null,
			"color_unlocked": null,
		},
	},
	{
		"id": "GridLayoutTest6",
		"title": "GridLayoutTest6",
		"desc": "GridLayoutTest6",
		"grid": "22-A",
		"max_unlocks": 1,
		"costs": {
			"cash_cents": 25,
			"cheese_crumbs": 2,
		},
		"prereqs": [
		],
		"effects": [],
		"ui": {
			"color_locked": null,
			"color_ready": null,
			"color_unlocked": null,
		},
	},
]
