class ApplicationController < ActionController::Base
  include MessageHelper
  allow_browser versions: :modern
  before_action :cleanup

  # Skip CSRF verification for OAuth callbacks (OmniAuth handles its own security)
  skip_before_action :verify_authenticity_token, only: [ :oauth_callback, :oauth_failure ]

  helper_method :current_user

  def current_user
    @current_user ||= User.find_by(id: session[:user_id]) if session[:user_id]
  end

  def current_location
    p = params.permit(:ecef_x, :ecef_y, :ecef_z, :lat, :lon, :address)

    x, y, z = cookies[:ecef_x]&.to_f, cookies[:ecef_y]&.to_f, cookies[:ecef_z]&.to_f

    if p[:ecef_x].present? && p[:ecef_y].present? && p[:ecef_z].present?
      x, y, z = p[:ecef_x].to_f, p[:ecef_y].to_f, p[:ecef_z].to_f
    elsif p[:lat].present? && p[:lon].present?
      x, y, z = MessageHelper.geo_to_cartesian(p[:lat].to_f, p[:lon].to_f)
    elsif p[:address].present?
      x, y, z = MessageHelper.address_to_cartesian(p[:address])
    end

    @location_available = x && y && z
    if @location_available
      cookies[:ecef_x], cookies[:ecef_y], cookies[:ecef_z] = x, y, z
      [ x, y, z ]
    else
      [ nil, nil, nil ]
    end
  end
  helper_method :current_location

  def oauth_callback
    auth = request.env["omniauth.auth"]

    Rails.logger.info "OAuth Data: #{auth.inspect}"

    user = User.find_or_create_from_oauth(auth)
    if user.nil?
      redirect_to root_path, alert: "Only @tamu.edu accounts are allowed." and return
    end

    session[:user_id] = user.id

    redirect_to chat_path, notice: "Signed in as #{user.name}!"
  end

  def require_login
    unless current_user
      redirect_to root_path, alert: "Please sign in for access."
    end
  end

  def require_admin
    unless current_user&.admin?
      redirect_back_or_to chat_path, alert: "Admin access only"
    end
  end

  def oauth_failure
    Rails.logger.error "OAuth Failure: #{params.inspect}"
    redirect_to root_path, alert: "Authentication failed: #{params[:message]}"
  end

  def logout
    session[:user_id] = nil
    redirect_to root_path, notice: "Signed out"
  end

  def cleanup
    Channel.cleanup_expired
    Message.cleanup_expired
  end

  def safe_return_to
    url_from(params[:return_to])
  end
  helper_method :safe_return_to
end
