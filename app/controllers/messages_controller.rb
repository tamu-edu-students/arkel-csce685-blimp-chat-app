class MessagesController < ApplicationController
  include MessageHelper
  before_action :require_login

  def create
    Rails.logger.info("Message creation params: #{params.inspect}")
    @message = current_user.messages.build(message_params)

    location_params = params.require(:message).permit(:lat, :lon, :address).to_h

    if @message.save
      redirect_to chat_path(location_params)
    else
      flash[:alert] = @message.errors.full_messages.join(", ")
      redirect_to chat_path(location_params)
    end
  end

  def destroy
    @message = Message.find(params[:id])
    @message.destroy
    redirect_to chat_path, notice: "Message deleted"
  end

  private

  def message_params
    p = params.require(:message).permit(:body, :user_id, :lat, :lon, :address, :delete_after, images: [])
    cartesian = if p[:lat].present? && p[:lon].present?
      MessageHelper.geo_to_cartesian(p[:lat].to_f, p[:lon].to_f)
    elsif p[:address].present?
      MessageHelper.address_to_cartesian(p[:address])
    elsif cookies[:lat].present? && cookies[:lon].present?
      MessageHelper.geo_to_cartesian(cookies[:lat].to_f, cookies[:lon].to_f)
    elsif cookies[:address].present?
      MessageHelper.address_to_cartesian(cookies[:address])
    else
      [ nil, nil, nil ]
    end
    Rails.logger.info("Cartesian coordinates: #{cartesian.inspect}")
    expires_at = if p[:delete_after].present?
      Time.current + p[:delete_after].to_i.minutes
    else
      nil
    end
    p.slice(:body, :user_id, :images).merge(
      ecef_x: cartesian[0],
      ecef_y: cartesian[1],
      ecef_z: cartesian[2],
      expires_at: expires_at
    )
  end

  def require_login
    unless current_user
      redirect_to root_path, alert: "Please log in to use the chat"
    end
  end

  def current_user
    @current_user ||= User.find_by(id: session[:user_id])
  end
end
