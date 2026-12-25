module OutagesHelper
  MODELS_OUT_OF_CREDIT = {
    "image_out_of_credit" => "The image model",
    "writing_out_of_credit" => "The writing model"
  }.freeze

  def outage_sentence(reason, otherwise:)
    model = MODELS_OUT_OF_CREDIT[reason]
    model ? "#{model} has run out of credit. Please contact Santi to top it up." : otherwise
  end
end
