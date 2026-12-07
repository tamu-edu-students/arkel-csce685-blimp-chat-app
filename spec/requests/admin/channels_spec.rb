require 'rails_helper'

# spec courtesy of Claude

RSpec.describe "Admin Channels", type: :request do
  let!(:user) do
    User.create!(email: 'user@tamu.edu', display_name: 'Test User', provider: 'google_oauth2', uid: '12345')
  end

  def login_user
    OmniAuth.config.test_mode = true
    OmniAuth.config.mock_auth[:google_oauth2] = OmniAuth::AuthHash.new(
      provider: 'google_oauth2',
      uid: '12345',
      info: { email: 'user@tamu.edu', name: 'Test User', image: nil }
    )
    get '/auth/google_oauth2/callback'
  end

  def create_channel(name)
    Channel.create!(
      name: name, radius: 500, default_ttl: 30, user: user,
      ecef_x: -606_693.0, ecef_y: -5_459_887.0, ecef_z: 3_229_843.0
    )
  end

  describe "GET /admin/channels" do
    context "as an admin" do
      before do
        user.update!(role: :admin)
        login_user
      end

      it "returns success" do
        get admin_channels_path
        expect(response).to have_http_status(:success)
      end

      it "lists channels" do
        create_channel('Admin Visible Channel')
        get admin_channels_path
        expect(response.body).to include('Admin Visible Channel')
      end
    end

    context "as a non-admin" do
      before { login_user }

      it "redirects to the chat page" do
        get admin_channels_path
        expect(response).to redirect_to(chat_path)
        expect(flash[:alert]).to eq("Admin access only")
      end
    end

    context "when not logged in" do
      it "does not render the page" do
        get admin_channels_path
        expect(response).to have_http_status(:redirect)
      end
    end
  end

  describe "DELETE /admin/channels/:id" do
    let!(:channel) { create_channel('Doomed Channel') }

    context "as an admin" do
      before do
        user.update!(role: :admin)
        login_user
      end

      it "deletes the channel" do
        expect {
          delete admin_channel_path(channel)
        }.to change(Channel, :count).by(-1)

        expect(response).to redirect_to(admin_channels_path)
        expect(flash[:notice]).to eq("Channel deleted")
      end
    end

    context "as a non-admin" do
      before { login_user }

      it "does not delete the channel" do
        expect {
          delete admin_channel_path(channel)
        }.not_to change(Channel, :count)

        expect(response).to redirect_to(chat_path)
      end
    end
  end
end
