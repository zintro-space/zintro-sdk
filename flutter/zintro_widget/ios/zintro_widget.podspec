Pod::Spec.new do |s|
  s.name = 'zintro_widget'
  s.version = '1.0.1'
  s.summary = 'Native ZinTro support widget for Flutter.'
  s.license = { :type => 'MIT', :file => '../LICENSE' }
  s.homepage = 'https://doc.zintro.space/widget-sdk'
  s.documentation_url = 'https://doc.zintro.space/widget-sdk'
  s.author = { 'ZinTro' => 'zintro@zintrust.com' }
  s.source = { :path => '.' }
  s.source_files = 'Classes/**/*'
  s.ios.deployment_target = '15.0'
  s.dependency 'Flutter'
  s.dependency 'ZintroWidgetKit', s.version.to_s
  s.swift_version = '5.9'
end
