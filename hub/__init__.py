"""The hub: keeps track of every coding-agent session on this machine.

Agents report what they are doing through small adapters (one per agent, see
hub/adapters). Each report becomes one generic event, and the hub folds the
events into a single state file that the desktop shell watches.
"""
