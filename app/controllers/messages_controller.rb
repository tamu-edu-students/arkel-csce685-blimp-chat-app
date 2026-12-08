class MessagesController < ApplicationController
  include MessageHelper
  before_action :require_login

  def create
    Rails.logger.info("Message creation params: #{params.inspect}")
    @message = current_user.messages.build(message_params)

    channel = @message.channel
    alert = if channel.present? && @message.distance_to(channel.ecef_x, channel.ecef_y, channel.ecef_z) > channel.radius
      "Can't send message from outside channel radius"
    elsif !@message.save
      @message.errors.full_messages.join(", ")
    else
      nil
    end
    redirect_to redirect_path(@message.channel_id), alert: alert
  end

  def destroy
    @message = Message.find(params[:id])
    if current_user.admin? || current_user.id == @message.channel&.user_id || current_user.id == @message.user_id
      @message.destroy
      redirect_to redirect_path(@message.channel_id), notice: "Message deleted"
    else
      redirect_to redirect_path(@message.channel_id), alert: "You don't have permission to delete this message"
    end
  end

  private

  def message_params
    p = params.require(:message).permit(:body, :channel_id, :delete_after, :delete_after_units, images: [])

    x, y, z = current_location
    raise ActionController::BadRequest, "Location required" if !(x && y && z)
    Rails.logger.info("Cartesian coordinates: (#{x}, #{y}, #{z})")

    expires_at = if p[:delete_after].present?
      multiplier = Message.delete_after_units.fetch(p[:delete_after_units].to_s, 1)
      Time.current + (p[:delete_after].to_f * multiplier).minutes
    else
      nil
    end

    p.slice(:body, :user_id, :channel_id, :images).merge(
      ecef_x: x,
      ecef_y: y,
      ecef_z: z,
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

  def redirect_path(channel_id)
    if channel_id.nil?
      chat_path
    else
      channel_path(channel_id)
    end
  end
end
