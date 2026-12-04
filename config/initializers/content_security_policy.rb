# The Content-Security-Policy: scripts only from the app itself (the importmap
# and its inline tags carry a per-request nonce), styles from the app and
# Google Fonts, nothing framed elsewhere, forms posting only here (and on to
# Google's sign-in). A slipped-in <script> or a hostile link can't run.
#
# style="" attributes stay allowed (style-src-attr): the week grid sets its
# geometry and calendar colours that way, and the select menu and the swipe
# preview copy markup that carries them.
Rails.application.configure do
  config.content_security_policy do |policy|
    policy.default_src :self
    policy.script_src :self
    policy.style_src :self, "https://fonts.googleapis.com"
    policy.style_src_attr :unsafe_inline
    policy.font_src :self, "https://fonts.gstatic.com"
    policy.img_src :self, :data
    policy.connect_src :self
    policy.worker_src :self
    policy.manifest_src :self
    policy.object_src :none
    policy.base_uri :self
    policy.frame_ancestors :self
    policy.form_action :self, "https://accounts.google.com"
  end

  # A fresh nonce per response (Turbo ignores nonces when it compares heads);
  # Turbo's progress bar reads it from csp_meta_tag for its <style>.
  config.content_security_policy_nonce_generator = ->(_request) { SecureRandom.base64(16) }
  config.content_security_policy_nonce_directives = %w[script-src style-src]
end
