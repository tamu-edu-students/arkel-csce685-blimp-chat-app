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
  end
end
