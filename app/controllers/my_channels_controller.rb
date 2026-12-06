class MyChannelsController < ApplicationController
  before_action :require_login

  def index
    @channels = current_user.channels
  end
end
