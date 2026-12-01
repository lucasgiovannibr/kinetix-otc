-- Weekly Task action types
WEEKLY_ACTION_SELECT_DIFFICULTY = 0
WEEKLY_ACTION_DELIVER_ITEM = 1
WEEKLY_ACTION_REFRESH_DATA = 2

MAX_WEEKLY_TRACKER_SLOTS = 9

-- Reward multiplier reached at each number of completed tasks
WEEKLY_THRESHOLDS = {0, 4, 8, 12, 16}
WEEKLY_MULTIPLIERS = {1, 2, 3, 5, 8}
WEEKLY_MAX_TASKS = 18
-- Hunting Task Points of each completed task, before the multiplier (Canary rules)
-- by difficulty (Beginner, Adept, Expert, Master)
WEEKLY_KILL_POINTS = { 25, 50, 100, 110 }
WEEKLY_DELIVERY_POINTS = 75

-- Difficulties of the weekly task board. The server sends the highest one allowed;
-- the levels only explain a locked button (they follow the Canary rules).
WEEKLY_DIFFICULTIES = {
    { id = 1, name = "Beginner", minLevel = 8 },
    { id = 2, name = "Adept",    minLevel = 30 },
    { id = 3, name = "Expert",   minLevel = 150 },
    { id = 4, name = "Master",   minLevel = 400 }
}

-- Default number of task slots (kill or delivery) per week.
WEEKLY_DEFAULT_TASK_SLOTS = 6

-- Soulseal points rewarded per completed task.
WEEKLY_SOULSEAL_POINTS_PER_TASK = 1
