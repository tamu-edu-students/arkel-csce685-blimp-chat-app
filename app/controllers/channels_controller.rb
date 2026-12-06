class ChannelsController < ApplicationController
  include MessageHelper
  before_action :require_login

  def show
    @channel = Channel.find(params[:id])
    if !@channel.present?
      redirect_to chats_path, alert: "Channel does not exist"
    end

    channel_query = Channel.where(id: params[:id])
    x, y, z = current_location
    if x && y && z
      @channels = Channel.within_radius(x, y, z)
        .or(channel_query)
        .order(name: :asc)
      @messages = Message.within_channel(@channel, x, y, z)
      @new_message = @channel.messages.build(
        ecef_x: x,
        ecef_y: y,
        ecef_z: z,
        delete_after: @channel.default_ttl,
        delete_after_units: @channel.default_ttl_units
      )
      if @new_message.distance_to(@channel.ecef_x, @channel.ecef_y, @channel.ecef_z) > @channel.radius
        @new_message = nil
      end
    else
      @channels = channel_query
      @messages = @channel.messages.order(created_at: :asc)
    end
  end

  def new
    x, y, z = current_location
    @channel = Channel.new(
      radius: 500,
      ecef_x: x,
      ecef_y: y,
      ecef_z: z,
      default_ttl: 30,
      default_ttl_units: :minutes,
      delete_after: 1,
      delete_after_units: :days
    )
  end

  def create
    @channel = current_user.channels.build(channel_params)
    return_to = url_from(params[:return_to])
    if @channel.save
      redirect_to return_to || @channel, notice: "Channel created successfully."
    else
      redirect_to return_to || chat_path, alert: @channel.errors.full_messages.join(", ")
    end
  end

  def destroy
    @channel = Channel.find(params[:id])
    return_to = url_from(params[:return_to])
    if @channel.user_id == current_user.id
      @channel.destroy
      redirect_to return_to || request.path, notice: "Channel deleted successfully."
    else
      redirect_to return_to || @channel, alert: "You are not authorized to delete this channel."
    end
  end

  private

  def channel_params
    p = params.require(:channel).permit(
      :name, :radius, :default_ttl, :default_ttl_units,
      :delete_after, :delete_after_units
    )

    if p[:delete_after].present?
      multiplier = Channel.delete_after_units.fetch(p[:delete_after_units].to_s, 1)
      p[:expires_at] = Time.current + (p[:delete_after].to_f * multiplier).minutes
    end

    p[:ecef_x], p[:ecef_y], p[:ecef_z] = current_location

    p.slice(:name, :radius, :default_ttl, :default_ttl_units, :expires_at, :ecef_x, :ecef_y, :ecef_z)
  end
end
