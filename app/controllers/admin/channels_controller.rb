module Admin
  class ChannelsController < ApplicationController
    include MessageHelper
    before_action :require_admin

    def index
      @channels = Channel.order(created_at: :asc).limit(1000)
    end

    def destroy
      @channel = Channel.find(params[:id])
      @channel.destroy
      redirect_to admin_channels_path, notice: "Channel deleted"
    end
  end
end
