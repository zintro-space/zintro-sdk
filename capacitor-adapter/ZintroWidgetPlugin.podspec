require 'json'

package = JSON.parse(File.read(File.join(__dir__, 'package.json')))

Pod::Spec.new do |s|
  s.name = 'ZintroWidgetPlugin'
  s.version = package['version']
  s.summary = package['description']
  s.license = { :type => package['license'], :file => 'LICENSE' }
  s.homepage = 'https://doc.zintro.space/widget-sdk'
  s.documentation_url = 'https://doc.zintro.space/widget-sdk'
  s.author = { 'ZinTro' => 'zintro@zintrust.com' }
  s.source = { :path => '.' }
  s.source_files = 'ios/Sources/**/*.swift'
  s.ios.deployment_target = '16.0'
  s.dependency 'Capacitor'
  # The host Podfile must also add:
  #   pod 'ZintroWidgetKit', :path => 'path/to/zintro-sdk/ios'
  s.dependency 'ZintroWidgetKit'
  s.swift_version = '5.9'
end
