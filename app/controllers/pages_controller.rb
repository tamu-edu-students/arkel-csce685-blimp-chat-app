class PagesController < ApplicationController
  def home
    if current_user
      redirect_to chat_path
    end
  end
end
