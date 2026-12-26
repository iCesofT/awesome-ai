#!/usr/bin/env ruby
require "yaml"

ROOT = File.expand_path("..", __dir__)
TOOLS = %w[Read Write Edit Grep Glob Bash Skill WebFetch WebSearch Agent NotebookEdit TodoWrite].freeze
PHASE = /\A0[1-5]-(planning|design|development|testing|deployment)-/

errors = []
skill_dirs = Dir[File.join(ROOT, "skills/*/")].map { |d| File.basename(d) }.sort
skill_names = skill_dirs.map { |d| d.sub(PHASE, "") }
readme = File.read(File.join(ROOT, "README.md"))

frontmatter = lambda do |path|
  raw = File.binread(path)
  errors << "#{path}: starts with a UTF-8 BOM" if raw.start_with?("\xEF\xBB\xBF".b)
  match = raw.force_encoding("UTF-8").match(/\A---\n(.*?)\n---\n/m)
  next errors << "#{path}: missing frontmatter" && nil unless match
  YAML.safe_load(match[1]) || {}
rescue Psych::Exception => e
  errors << "#{path}: invalid YAML (#{e.message})"
  nil
end

Dir[File.join(ROOT, "agents/*.agent.md")].sort.each do |path|
  slug = File.basename(path, ".agent.md")
  fm = frontmatter.call(path) or next
  errors << "#{path}: name must be '#{slug}'" unless fm["name"] == slug
  errors << "#{path}: missing description" if fm["description"].to_s.strip.empty?
  tools = fm["tools"].is_a?(String) ? fm["tools"].split(",").map(&:strip) : Array(fm["tools"])
  tools.reject { |t| TOOLS.include?(t) || t.start_with?("mcp__") }.each { |t| errors << "#{path}: unknown tool '#{t}'" }
  Array(fm["skills"]).reject { |s| skill_dirs.include?(s) }.each { |s| errors << "#{path}: unknown skill '#{s}'" }
  errors << "README.md: agent '#{slug}' not listed" unless readme.include?("agents/#{slug}.agent.md")
end

skill_dirs.each do |dir|
  path = File.join(ROOT, "skills", dir, "SKILL.md")
  next errors << "skills/#{dir}: missing SKILL.md" unless File.exist?(path)
  errors << "skills/#{dir}: directory must start with a phase prefix" unless dir.match?(PHASE)
  fm = frontmatter.call(path) or next
  expected = dir.sub(PHASE, "")
  errors << "#{path}: name must be '#{expected}'" unless fm["name"] == expected
  errors << "#{path}: missing description" if fm["description"].to_s.strip.empty?
  text = File.read(path)
  text.scan(%r{(?<![\w/])(?:references|resources|assets|scripts)/[\w./-]+\.(?:md|ya?ml|json|py|sh|txt)}).uniq.each do |ref|
    errors << "#{path}: cites missing file #{ref}" unless File.exist?(File.join(ROOT, "skills", dir, ref))
  end
  text.scan(/^## (?:Related Skills|See Also)\n(.*?)(?=^## |\z)/m).flatten.join.scan(/`([a-z0-9-]+)`/).flatten.uniq.each do |ref|
    errors << "#{path}: related skill '#{ref}' does not exist" unless skill_names.include?(ref)
  end
  errors << "README.md: skill '#{dir}' not listed" unless readme.include?("`#{dir}`")
end

if errors.empty?
  puts "OK: #{Dir[File.join(ROOT, 'agents/*.agent.md')].size} agents, #{skill_dirs.size} skills"
else
  puts errors
  exit 1
end
