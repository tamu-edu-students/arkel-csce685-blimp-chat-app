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
    redirect_to redirect_path(location_params, @message.channel_id), alert: alert
  end

  def destroy
    @message = Message.find(params[:id])
    if @message.user_id == current_user.id
      @message.destroy
      redirect_to redirect_path(params.permit(:lat, :lon, :address), @message.channel_id), notice: "Message deleted"
    else
      redirect_to redirect_path(params.permit(:lat, :lon, :address), @message.channel_id), alert: "You don't have permission to delete this message"
    end
  end

  private

  def message_params
    p = params.require(:message).permit(:body, :user_id, :channel_id, :lat, :lon, :address, :delete_after, images: [])

    cartesian = current_location
    if cartesian.nil? || cartesian.any?(&:nil?)
      # fallback to center of channel if lat/lon/address is not provided
      p = p.require(:channel_id)
      channel = Channel.find_by(id: p[:channel_id])
      if channel.nil?
        Rails.logger.error("Channel not found for ID: #{p[:channel_id]}")
        raise ActiveRecord::RecordNotFound, "Channel not found"
      end
      cartesian = [ channel.ecef_x, channel.ecef_y, channel.ecef_z ] if channel
    end
    Rails.logger.info("Cartesian coordinates: #{cartesian.inspect}")

    expires_at = if p[:delete_after].present?
      multiplier = Message.delete_after_units.fetch(p[:delete_after_units].to_s, 1)
      p[:expires_at] = Time.current + (p[:delete_after].to_f * multiplier).minutes
    else
      nil
    end

    p.slice(:body, :user_id, :channel_id, :images).merge(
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

  def redirect_path(location_params, channel_id)
    if channel_id.nil?
      chat_path(location_params)
    else
      channel_path(channel_id, location_params)
    end
  end
end
