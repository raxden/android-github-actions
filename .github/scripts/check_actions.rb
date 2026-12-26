# Checks every <action>/action.yml of the repo. Plain Ruby, standard library only.
# Rules: valid YAML, name, description, runs.using composite, every run step has
# shell, and no "${{" inside a run block (inputs must go through env:).
# Known old violations are listed in .github/scripts/run-expression-allowlist.txt
# ("<path>|<step name>" per line). The check fails on new ones and on stale entries.
# Usage: ruby .github/scripts/check_actions.rb   (run from the repo root)
require "yaml"

allow_file = File.join(__dir__, "run-expression-allowlist.txt")
allowed = File.readlines(allow_file, chomp: true)
              .map(&:strip).reject { |l| l.empty? || l.start_with?("#") }
used = []
errors = []

Dir.glob("*/action.yml").sort.each do |path|
  begin
    doc = YAML.load_file(path)
  rescue Psych::Exception => e
    errors << "#{path}: invalid YAML (#{e.message})"
    next
  end
  unless doc.is_a?(Hash)
    errors << "#{path}: not a YAML mapping"
    next
  end
  %w[name description].each do |key|
    errors << "#{path}: missing '#{key}'" if doc[key].to_s.strip.empty?
  end
  runs = doc["runs"]
  unless runs.is_a?(Hash) && runs["using"] == "composite"
    errors << "#{path}: runs.using must be 'composite'"
    next
  end
  steps = runs["steps"]
  unless steps.is_a?(Array) && !steps.empty?
    errors << "#{path}: runs.steps is missing or empty"
    next
  end
  steps.each_with_index do |step, i|
    next unless step.is_a?(Hash) && step.key?("run")
    label = step["name"] || "step ##{i + 1}"
    errors << "#{path}: step '#{label}' has run without shell" if step["shell"].to_s.empty?
    next unless step["run"].to_s.include?("${{")
    key = "#{path}|#{label}"
    if allowed.include?(key)
      used << key
    else
      errors << "#{path}: step '#{label}' uses ${{ }} inside run (pass it through env:)"
    end
  end
end

(allowed - used).each do |key|
  errors << "allowlist entry no longer needed, remove it: #{key}"
end

if errors.empty?
  puts "action.yml check passed (#{Dir.glob('*/action.yml').size} actions, #{used.size} allowlisted)"
else
  errors.each { |e| puts "::error::#{e}" }
  exit 1
end
