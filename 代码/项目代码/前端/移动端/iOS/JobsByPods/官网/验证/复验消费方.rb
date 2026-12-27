# frozen_string_literal: true
# 在临时工作空间中复用消费方的静态 Framework 和当前副本的测试快照。
require 'fileutils'
require 'tmpdir'
require 'digest'
require 'json'
require 'xcodeproj'

abort 'ruby 复验消费方.rb <可用模拟器 UDID>' unless ARGV.length == 1
host = File.realpath('../../..', __dir__)
device = ARGV.fetch(0)
abort '需要模拟器 UDID' unless device.match?(/\A[\da-fA-F-]{36}\z/)
source = File.join(__dir__, '用例')
abort '请先核对已有 Pods 与锁文件' unless FileUtils.compare_file(File.join(host, 'Podfile.lock'), File.join(host, 'Pods', 'Manifest.lock'))
targets = Dir.glob(File.join(host, 'Pods/Target Support Files/Pods-*')).map { |p| File.basename(p) }
aggregate = (targets & %w[Pods-RepairWorkbench Pods-JobsLanguageLearning]).fetch(0)
pods = File.read(File.join(host, 'Podfile.deps')).scan(/^\s*pod\s+['"]([^'"]+)['"].*?:path\s*=>\s*['"]JobsByPods\/[^'"]+@Pods['"]/).flatten.uniq
# 保存成 .swift.txt，避免宽泛的源码扫描把 XCTest 加入产品。
tests = {}
Dir.glob(File.join(source, '*', '*.swift.txt')).sort.each do |file|
  pod = File.basename(File.dirname(file))
  abort "未在宿主清单中声明 #{pod}" unless pods.include?(pod)
  (tests[pod] ||= []) << file
end
abort '未匹配到消费方组件的测试' if tests.empty?
Dir.mktmpdir('jobs-components-') do |out|
  Dir.chdir(out) do
    %w[Pods JobsByPods Podfile Podfile.deps Podfile.lock].each do |item|
      FileUtils.cp_r(File.join(host, item), '.')
    end
    podproject = Xcodeproj::Project.open('Pods/Pods.xcodeproj')
    podtarget = podproject.targets.detect { |target| target.name == aggregate }
    abort '找不到宿主 Pods 聚合目标' unless podtarget
    deployment = podtarget.build_configurations.first.build_settings.fetch('IPHONEOS_DEPLOYMENT_TARGET')
    project = Xcodeproj::Project.new('Replay.xcodeproj')
    target = project.new_target(:unit_test_bundle, 'Replay', :ios, deployment)
    hashes = {}
    tests.each do |pod, files|
      matched = podproject.targets.detect { |candidate| candidate.name == pod }
      abort "宿主未包含 #{pod}" unless matched
      compiled = matched.source_build_phase.files_references.compact.map { |file| file.real_path.realpath }
      expected = File.realpath("JobsByPods/#{pod}@Pods") + '/'
      abort "来源错误 #{pod}" unless compiled.any? { |file| file.to_s.start_with?(expected) && file.extname == '.swift' }
      files.each do |file|
        relative = file.delete_prefix(source + '/').delete_suffix('.txt')
        dest = File.join('Tests', relative)
        FileUtils.mkdir_p(File.dirname(dest))
        FileUtils.cp(file, dest)
        hashes[relative] = Digest::SHA256.file(dest).hexdigest
        target.add_file_references([project.main_group.new_file(dest)])
      end
    end
    puts JSON.pretty_generate(hashes)
    conf = project.main_group.new_file("Pods/Target Support Files/#{aggregate}/#{aggregate}.debug.xcconfig")
    target.build_configurations.each do |cfg|
      cfg.base_configuration_reference = conf
      cfg.build_settings.update(
        'GENERATE_INFOPLIST_FILE' => 'YES',
        'PRODUCT_BUNDLE_IDENTIFIER' => 'com.jobskits.ComponentReplay',
        'SWIFT_VERSION' => '5.0',
        'SWIFT_OBJC_BRIDGING_HEADER' => '',
        'LD_RUNPATH_SEARCH_PATHS' => '$(inherited) @loader_path/Frameworks @executable_path/Frameworks'
      )
    end
    project.save
    workspace = Xcodeproj::Workspace.new('Replay.xcodeproj', 'Pods/Pods.xcodeproj')
    workspace.save_as('Replay.xcworkspace')
    scheme = Xcodeproj::XCScheme.new
    scheme.add_build_target(podtarget, false)
    scheme.add_build_target(target, false)
    scheme.add_test_target(target)
    scheme.save_as('Replay.xcodeproj', 'Replay', true)
    file = 'Replay.xcodeproj/xcshareddata/xcschemes/Replay.xcscheme'
    File.write(file, File.read(file).gsub('container:Pods.xcodeproj', 'container:Pods/Pods.xcodeproj'))
    puts "测试 #{tests.size} 个消费方组件，#{hashes.size} 个测试文件"
    STDOUT.flush
    args = ['xcodebuild', '-workspace', 'Replay.xcworkspace', '-scheme', 'Replay',
            '-configuration', 'Debug', '-sdk', 'iphonesimulator', '-destination', "id=#{device}",
            '-parallel-testing-enabled', 'NO', '-jobs', '2', '-disableAutomaticPackageResolution',
            '-skipPackageUpdates', '-derivedDataPath', File.join(out, 'dd'),
            'COMPILER_INDEX_STORE_ENABLE=NO', 'DEBUG_INFORMATION_FORMAT=dwarf', 'ONLY_ACTIVE_ARCH=YES',
            'ENABLE_TESTABILITY=YES', 'ARCHS=arm64', 'CODE_SIGNING_ALLOWED=NO', 'OTHER_SWIFT_FLAGS=$(inherited) -j2',
            'test']
    abort '组件复验未通过' unless system(*args)
  end
end
