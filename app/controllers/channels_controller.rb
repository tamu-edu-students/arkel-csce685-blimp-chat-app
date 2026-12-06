class ChannelsController < ApplicationController
  include MessageHelper
  before_action :require_login

  def show
    @channel = Channel.find(params[:id])
    if !@channel.present?
      flash[:alert] = "Channel no longer exists"
      redirect_to chats_path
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
    @channel = Channel.build(
      radius: 500,
      ecef_x: x,
      ecef_y: y,
      ecef_z: z,
      default_ttl: 30,
      default_ttl_units: 1,
      delete_after: 1,
      delete_after_units: 24 * 60
    )
  end

  def create
    @channel = current_user.channels.build(channel_params)
    if @channel.save
      redirect_to @channel, notice: "Channel created successfully."
    else
      flash[:alert] = @channel.errors.full_messages.join(", ")
      redirect_to chat_path
    end
  end

  def destroy
    @channel = Channel.find(params[:id])
    if @channel.user == current_user
      @channel.destroy
      redirect_to chat_path, notice: "Channel deleted successfully."
    else
      redirect_to @channel, alert: "You are not authorized to delete this channel."
    end
  end

  def give_to
    @channel = Channel.find(params[:id])
    @user = User.find_by(id: params[:user_id])

    if @channel.user == current_user
      if @user
        @channel.update(user: @user)
        redirect_to @channel, notice: "Channel ownership transferred to #{@user.name}."
      else
        redirect_to @channel, alert: "User not found."
      end
    else
      redirect_to @channel, alert: "You are not authorized to transfer this channel."
    end
  end

  private

  def channel_params
    permitted = params.require(:channel).permit(
      :name, :radius, :default_ttl, :default_ttl_units,
      :lat, :lon, :address,
      :delete_after, :delete_after_units
    )

    if p[:delete_after].present?
      permitted[:expires_at] = Time.current + (p[:delete_after].to_f * p[:delete_after_units].to_f).minutes
    end

    if permitted[:ecef_x].blank? || permitted[:ecef_y].blank? || permitted[:ecef_z].blank?
      x, y, z = current_location
      permitted[:ecef_x] = x
      permitted[:ecef_y] = y
      permitted[:ecef_z] = z
    end

    permitted.slice(:name, :radius, :default_ttl, :default_ttl_units, :expires_at, :ecef_x, :ecef_y, :ecef_z)
  end
end
