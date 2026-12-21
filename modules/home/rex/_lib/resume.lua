rex.set("resume.defaults", true)

-- The Pi launcher supplies current store paths on every start. Saving them
-- would duplicate extensions and break resume after garbage collection.
for _, flag in ipairs({ "--extension", "--system-prompt", "--append-system-prompt", "--session" }) do
  rex.set("resume.trust.pi.flags." .. flag, { "drop", values = 1 })
end
for _, flag in ipairs({ "--resume", "-r", "--continue", "-c" }) do
  rex.set("resume.trust.pi.flags." .. flag, "drop")
end
