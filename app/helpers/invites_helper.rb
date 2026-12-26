module InvitesHelper
  INVITE_EMAIL = "santiagosan.osp@gmail.com".freeze

  def invite_email_link
    mail_to INVITE_EMAIL, subject: "Wayleaf invite", class: "inline-block max-w-full break-words font-medium text-accent underline"
  end
end
