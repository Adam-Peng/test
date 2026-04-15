#!/usr/bin/env ruby

require "fileutils"
require "pathname"
require "xcodeproj"

ROOT = Pathname.new(__dir__).join("..").realpath
PROJECT_PATH = ROOT.join("Angela.xcodeproj")

FileUtils.rm_rf(PROJECT_PATH)

project = Xcodeproj::Project.new(PROJECT_PATH.to_s)
project.root_object.attributes["LastSwiftUpdateCheck"] = "1600"
project.root_object.attributes["LastUpgradeCheck"] = "1600"

common_settings = {
  "IPHONEOS_DEPLOYMENT_TARGET" => "17.0",
  "SWIFT_VERSION" => "5.0",
  "TARGETED_DEVICE_FAMILY" => "1",
  "CODE_SIGN_STYLE" => "Automatic",
  "CLANG_CXX_LANGUAGE_STANDARD" => "gnu++17",
  "CLANG_CXX_LIBRARY" => "libc++"
}

app_target = project.new_target(:application, "Angela", :ios, "17.0")
test_target = project.new_target(:unit_test_bundle, "AngelaTests", :ios, "17.0")
test_target.add_dependency(app_target)

def apply_settings(target, settings)
  target.build_configurations.each do |configuration|
    configuration.build_settings.merge!(settings)
  end
end

apply_settings(app_target, common_settings.merge(
  "PRODUCT_BUNDLE_IDENTIFIER" => "com.bo.angela",
  "INFOPLIST_FILE" => "Angela/Info.plist",
  "CODE_SIGN_ENTITLEMENTS" => "Angela/Angela.entitlements",
  "PRODUCT_NAME" => "Angela"
))

bridging_header = ROOT.join("Angela/Angela-Bridging-Header.h")
if bridging_header.exist?
  apply_settings(app_target, "SWIFT_OBJC_BRIDGING_HEADER" => "Angela/Angela-Bridging-Header.h")
end

apply_settings(test_target, common_settings.merge(
  "PRODUCT_BUNDLE_IDENTIFIER" => "com.bo.angela.tests",
  "INFOPLIST_FILE" => "AngelaTests/Info.plist",
  "PRODUCT_NAME" => "AngelaTests",
  "TEST_HOST" => "$(BUILT_PRODUCTS_DIR)/Angela.app/$(BUNDLE_EXECUTABLE_FOLDER_PATH)/Angela",
  "BUNDLE_LOADER" => "$(TEST_HOST)"
))

def group_for(project, relative_path)
  parts = Pathname.new(relative_path).dirname.each_filename.to_a
  parts.reduce(project.main_group) do |group, part|
    group[part] || group.new_group(part)
  end
end

def add_source(project, target, relative_path)
  group = group_for(project, relative_path)
  file_ref = group.new_file(relative_path)
  target.source_build_phase.add_file_reference(file_ref)
end

def add_resource(project, target, relative_path)
  group = group_for(project, relative_path)
  file_ref = group.new_file(relative_path)
  target.resources_build_phase.add_file_reference(file_ref)
end

def normalize_sdk_framework_references(project)
  project.files.each do |file_ref|
    match = file_ref.path&.match(%r{(?:Platforms/[^/]+\.platform/Developer/SDKs/[^/]+\.sdk/)?System/Library/Frameworks/([^/]+\.framework)\z})
    next unless match

    file_ref.name ||= match[1]
    file_ref.path = "System/Library/Frameworks/#{match[1]}"
    file_ref.source_tree = "SDKROOT"
  end
end

Dir.chdir(ROOT) do
  Dir.glob("Angela/**/*.{swift,mm}").sort.each do |path|
    add_source(project, app_target, path)
  end

  Dir.glob("AngelaTests/**/*.swift").sort.each do |path|
    add_source(project, test_target, path)
  end

  ["Angela/Resources/LUTs", "Vendor/runtime-artifacts/qwen3.5-0.8b"].each do |resource_dir|
    next unless File.directory?(resource_dir)

    Dir.glob("#{resource_dir}/**/*", File::FNM_DOTMATCH).sort.each do |path|
      next if File.directory?(path)
      next if [".", ".."].include?(File.basename(path))

      add_resource(project, app_target, path)
    end
  end
end

frameworks_group = project.frameworks_group
["AVFoundation", "Vision", "CoreImage", "Photos", "UIKit", "SwiftUI", "Accelerate", "Metal"].each do |framework_name|
  file_ref = frameworks_group.new_file("System/Library/Frameworks/#{framework_name}.framework")
  file_ref.source_tree = "SDKROOT"
  app_target.frameworks_build_phase.add_file_reference(file_ref)
end

xcframework_path = ROOT.join("Vendor/llama.cpp/MuseLlamaMtmd.xcframework")
if xcframework_path.exist?
  file_ref = frameworks_group.new_file(xcframework_path.relative_path_from(ROOT).to_s)
  app_target.frameworks_build_phase.add_file_reference(file_ref)
end

normalize_sdk_framework_references(project)
project.predictabilize_uuids
project.predictabilize_uuids

scheme = Xcodeproj::XCScheme.new
scheme.add_build_target(app_target)
scheme.add_test_target(test_target)
scheme.set_launch_target(app_target)
scheme.save_as(PROJECT_PATH, "Angela", true)

project.save
