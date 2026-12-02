class ChatsController < ApplicationController
  include MessageHelper
  before_action :require_login

  def index
    x, y, z = cartesian
    # Check if geocoding was successful (coordinates are not nil)
    if x && y && z
      Message.cleanup_expired_messages
      @messages = Message.within_radius(x, y, z)
      @new_message = Message.new
    else
      # Geocoding failed, show empty state
      @messages = []
      @new_message = nil
    end
  end

  private

  def cartesian
    p = params.permit(:lat, :lon, :address)

    if p[:lat].present? && p[:lon].present?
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
  end

  def current_user
    @current_user ||= User.find_by(id: session[:user_id])
  end
  helper_method :current_user

  def require_login
    unless current_user
      redirect_to root_path, alert: "Please log in to use the chat"
    end
  end
end
