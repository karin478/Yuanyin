require "yaml"
jobs = YAML.load_file(".github/workflows/release.yml").fetch("jobs")
raise unless jobs.fetch("build").fetch("permissions") == {"contents" => "read"}
raise unless jobs.fetch("publish").fetch("needs") == "build"
raise unless jobs.fetch("publish").fetch("permissions") == {"contents" => "write"}
Dir[".github/workflows/*.yml"].each do |f|
  raw = File.read(f)
  raise if raw.match?(/pull_request_target|self-hosted|\$\{\{\s*github\.event\./)
  raw.scan(/uses: (\S+)/).flatten.each do |action|
    raise action unless action.match?(%r{\Aactions/(checkout|upload-artifact|download-artifact)@[0-9a-f]{40}\z})
  end
  raw.scan(/uses: actions\/checkout.*\n.*\n.*persist-credentials: false/).size == raw.scan(/uses: actions\/checkout/).size or raise
  YAML.load_file(f)
end
puts "PASS workflow sources, permissions and pins"
