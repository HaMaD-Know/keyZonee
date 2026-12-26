#!/usr/bin/env ruby
# frozen_string_literal: true

# Generates KeyZonee.xcodeproj from the files on disk.
#
# Usage: gem install xcodeproj -v 1.28.1 && ruby Scripts/generate_project.rb
#
# The project is committed, so this is only needed after adding, moving or deleting files.
# It runs on macOS, Linux and Windows.

require 'fileutils'
require 'xcodeproj'

ROOT = File.expand_path('..', __dir__)
PROJECT_PATH = File.join(ROOT, 'KeyZonee.xcodeproj')
VERSION = '1.0.0'
BUILD = '1'
APP_ID = 'com.keyzonee.app'

Dir.chdir(ROOT)
FileUtils.rm_rf(PROJECT_PATH)
project = Xcodeproj::Project.new(PROJECT_PATH, false, 77)
project.root_object.attributes['LastSwiftUpdateCheck'] = '2600'
project.root_object.attributes['LastUpgradeCheck'] = '2600'
project.root_object.attributes['ORGANIZATIONNAME'] = 'KeyZonee contributors'

app = project.new_target(:application, 'KeyZonee', :ios, '17.0', nil, :swift)
keyboard = project.new_target(:app_extension, 'KeyboardExtension', :ios, '17.0', nil, :swift)
unit_tests = project.new_target(:unit_test_bundle, 'KeyZoneeTests', :ios, '17.0', nil, :swift)
ui_tests = project.new_target(:ui_test_bundle, 'KeyZoneeUITests', :ios, '17.0', nil, :swift)

# xcodeproj links Foundation explicitly; Swift links system frameworks automatically.
project.targets.each { |target| target.frameworks_build_phase.clear }
project.frameworks_group.remove_from_project

# Adds a directory as a group and its files to the given targets.
def add_directory(project, path, targets, parent: nil, only: nil)
  group = (parent || project.main_group).new_group(File.basename(path), File.basename(path))
  Dir.children(path).sort.each do |name|
    next if name.start_with?('.')

    full = File.join(path, name)
    if File.directory?(full) && !name.end_with?('.xcassets')
      add_directory(project, full, targets, parent: group, only: only)
      next
    end
    file = group.new_reference(name)
    chosen = only ? only.call(full, targets) : targets
    case File.extname(name)
    when '.swift' then chosen.each { |target| target.source_build_phase.add_file_reference(file, true) }
    when '.xcassets', '.xcprivacy', '.tsv', '.bin', '.json'
      chosen.each { |target| target.resources_build_phase.add_file_reference(file, true) }
    end
  end
  group
end

add_directory(project, 'KeyZonee', [app])
# The app embeds the real keyboard as its live preview, so it compiles the same sources,
# except for the view controller that only makes sense inside an extension.
add_directory(project, 'KeyboardExtension', [app, keyboard], only: lambda { |path, targets|
  path.end_with?('KeyboardViewController.swift') ? [keyboard] : targets
})
add_directory(project, 'Shared', [app, keyboard])
tests = project.main_group.new_group('Tests', 'Tests')
add_directory(project, 'Tests/KeyZoneeTests', [unit_tests], parent: tests)
add_directory(project, 'Tests/KeyZoneeUITests', [ui_tests], parent: tests)

documents = project.main_group.new_group('Documents')
%w[LICENSE PRIVACY.md THIRD_PARTY_NOTICES.md].each do |name|
  app.resources_build_phase.add_file_reference(documents.new_reference(name), true)
end
%w[README.md CHANGELOG.md CONTRIBUTING.md].each { |name| documents.new_reference(name) }

app.add_dependency(keyboard)
embed = app.new_copy_files_build_phase('Embed Foundation Extensions')
embed.symbol_dst_subfolder_spec = :plug_ins
embed.add_file_reference(keyboard.product_reference, true).settings = { 'ATTRIBUTES' => ['RemoveHeadersOnCopy'] }
unit_tests.add_dependency(app)
ui_tests.add_dependency(app)

project.root_object.attributes['TargetAttributes'] = {
  app.uuid => { 'CreatedOnToolsVersion' => '26.0' },
  keyboard.uuid => { 'CreatedOnToolsVersion' => '26.0' },
  unit_tests.uuid => { 'CreatedOnToolsVersion' => '26.0', 'TestTargetID' => app.uuid },
  ui_tests.uuid => { 'CreatedOnToolsVersion' => '26.0', 'TestTargetID' => app.uuid }
}

project.build_configurations.each do |configuration|
  configuration.build_settings.merge!(
    'IPHONEOS_DEPLOYMENT_TARGET' => '17.0',
    'TARGETED_DEVICE_FAMILY' => '1,2',
    'SUPPORTED_PLATFORMS' => 'iphoneos iphonesimulator',
    'SUPPORTS_MACCATALYST' => 'NO',
    'SWIFT_VERSION' => '5.0',
    'MARKETING_VERSION' => VERSION,
    'CURRENT_PROJECT_VERSION' => BUILD,
    'CODE_SIGN_STYLE' => 'Automatic',
    'DEVELOPMENT_TEAM' => '',
    'ENABLE_USER_SCRIPT_SANDBOXING' => 'YES',
    'GENERATE_INFOPLIST_FILE' => 'NO',
    'LOCALIZATION_PREFERS_STRING_CATALOGS' => 'YES',
    'CLANG_ENABLE_MODULES' => 'YES',
    'ENABLE_BITCODE' => 'NO'
  )
  if configuration.name == 'Release'
    configuration.build_settings.merge!(
      'ARCHS' => 'arm64',
      'SWIFT_COMPILATION_MODE' => 'wholemodule',
      'SWIFT_OPTIMIZATION_LEVEL' => '-O',
      'DEBUG_INFORMATION_FORMAT' => 'dwarf-with-dsym',
      'VALIDATE_PRODUCT' => 'YES'
    )
  else
    configuration.build_settings.merge!('ENABLE_TESTABILITY' => 'YES', 'ONLY_ACTIVE_ARCH' => 'YES')
  end
end

def configure(target, settings)
  target.build_configurations.each do |configuration|
    # Start from a clean slate so that project-level settings apply everywhere.
    configuration.build_settings.clear
    configuration.build_settings.merge!(settings)
  end
end

configure(app,
  'PRODUCT_NAME' => '$(TARGET_NAME)',
  'PRODUCT_BUNDLE_IDENTIFIER' => APP_ID,
  'INFOPLIST_FILE' => 'KeyZonee/Info.plist',
  'CODE_SIGN_ENTITLEMENTS' => 'KeyZonee/KeyZonee.entitlements',
  'ASSETCATALOG_COMPILER_APPICON_NAME' => 'AppIcon',
  'ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME' => 'AccentColor',
  'LD_RUNPATH_SEARCH_PATHS' => ['$(inherited)', '@executable_path/Frameworks'])
configure(keyboard,
  'PRODUCT_NAME' => '$(TARGET_NAME)',
  'PRODUCT_BUNDLE_IDENTIFIER' => "#{APP_ID}.keyboard",
  'INFOPLIST_FILE' => 'KeyboardExtension/Info.plist',
  'CODE_SIGN_ENTITLEMENTS' => 'KeyboardExtension/KeyboardExtension.entitlements',
  'APPLICATION_EXTENSION_API_ONLY' => 'YES',
  'SKIP_INSTALL' => 'YES',
  'LD_RUNPATH_SEARCH_PATHS' => ['$(inherited)', '@executable_path/Frameworks', '@executable_path/../../Frameworks'])
configure(unit_tests,
  'PRODUCT_NAME' => '$(TARGET_NAME)',
  'PRODUCT_BUNDLE_IDENTIFIER' => "#{APP_ID}.tests",
  'GENERATE_INFOPLIST_FILE' => 'YES',
  'BUNDLE_LOADER' => '$(TEST_HOST)',
  'TEST_HOST' => '$(BUILT_PRODUCTS_DIR)/KeyZonee.app/$(BUNDLE_EXECUTABLE_FOLDER_PATH)/KeyZonee',
  'LD_RUNPATH_SEARCH_PATHS' => ['$(inherited)', '@executable_path/Frameworks', '@loader_path/Frameworks'])
configure(ui_tests,
  'PRODUCT_NAME' => '$(TARGET_NAME)',
  'PRODUCT_BUNDLE_IDENTIFIER' => "#{APP_ID}.uitests",
  'GENERATE_INFOPLIST_FILE' => 'YES',
  'TEST_TARGET_NAME' => 'KeyZonee',
  'LD_RUNPATH_SEARCH_PATHS' => ['$(inherited)', '@executable_path/Frameworks', '@loader_path/Frameworks'])

# Reproducible object identifiers keep diffs small when the project is regenerated.
project.predictabilize_uuids
project.root_object.attributes['TargetAttributes'] = project.targets.to_h do |target|
  attributes = { 'CreatedOnToolsVersion' => '26.0' }
  attributes['TestTargetID'] = app.uuid if [unit_tests, ui_tests].include?(target)
  [target.uuid, attributes]
end
project.save

scheme = Xcodeproj::XCScheme.new
scheme.add_build_target(app)
scheme.add_build_target(keyboard, false)
[unit_tests, ui_tests].each do |target|
  testable = Xcodeproj::XCScheme::TestAction::TestableReference.new(target)
  testable.parallelizable = false
  scheme.test_action.add_testable(testable)
end
scheme.set_launch_target(app)
scheme.save_as(PROJECT_PATH, 'KeyZonee', true)

puts "Generated #{PROJECT_PATH} with targets: #{project.targets.map(&:name).join(', ')}"
