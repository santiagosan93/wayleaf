module ProviderErrors
  def google_error(code, message, status: "RESOURCE_EXHAUSTED", details: nil)
    { error: { code: code, message: message, status: status, details: details }.compact }.to_json
  end

  def depleted_credits
    google_error(402, "Your prepayment credits are depleted. Please go to AI Studio at https://ai.studio/projects to manage your project and billing.", status: "FAILED_PRECONDITION")
  end

  def project_spending_cap
    google_error(429, "Your project has exceeded its monthly spending cap. Please go to AI Studio at https://ai.studio/spend to manage your project spend cap.")
  end

  def billing_account_spending_cap
    google_error(429, "Your billing account has exceeded its monthly spending cap. Please go to AI Studio at https://ai.studio/billing to manage your spend cap.")
  end

  def depleted_credits_as_429
    google_error(429, "Your prepayment credits are depleted. Please go to AI Studio at https://ai.studio/projects to manage your project and billing.")
  end

  def busy_429s
    {
      "a per-minute quota" => google_error(429, "You exceeded your current quota, please check your plan and billing details. Quota exceeded for metric: generativelanguage.googleapis.com/generate_requests_per_model, limit: 10. Please retry in 21s.", details: [ { "@type": "type.googleapis.com/google.rpc.QuotaFailure", violations: [ { quotaId: "GenerateRequestsPerMinutePerProjectPerModel" } ] } ]),
      "a spend-based rate limit" => google_error(429, "Your project has exceeded its spend-based rate limit. Please retry in a few minutes."),
      "an exhausted resource" => google_error(429, "Resource has been exhausted (e.g. check quota).")
    }
  end
end

RSpec.configure do |config|
  config.include ProviderErrors
end
