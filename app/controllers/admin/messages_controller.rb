module Admin
  class MessagesController < ApplicationController
    before_action :require_admin

    def index
      @messages = Message.order(created_at: :desc).limit(1000)
    end

    def destroy
      Message.find(params[:id]).destroy
      redirect_to admin_messages_path, notice: "Message deleted successfully"
    end

    private

    def require_admin
      unless current_user&.admin?
        redirect_to chat_path, alert: "Admin access only"
      end
    end
  end
end
