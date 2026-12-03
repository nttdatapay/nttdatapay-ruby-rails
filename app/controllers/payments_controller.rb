
class PaymentsController < ApplicationController
  skip_before_action :verify_authenticity_token, only: :atom_response

  def index
  end

  def authenticate
    result = AtomPaymentService.new.create_auth_token(
      amount: params[:amount].presence || "1",
      email: params[:email].presence || "test.user@gmail.com",
      mobile: params[:mobile].presence || "8888888888"
    )

    render json: result
  rescue AtomPaymentService::Error => e
    Rails.logger.error("Atom AUTH failed: #{e.message}")
    render json: { success: false, error: e.message },
           status: :bad_gateway
  end

  def atom_response
    result = AtomPaymentService.new.process_response(params[:encData])
    render json: result
  rescue AtomPaymentService::Error => e
    Rails.logger.error("Atom response processing failed: #{e.message}")

    render json: {
      success: false,
      message: "Transaction response could not be verified"
    }, status: :unprocessable_entity
  end
end