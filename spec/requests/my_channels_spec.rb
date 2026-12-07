require 'rails_helper'

# spec courtesy of Claude

RSpec.describe "MyChannels", type: :request do
  let!(:user) do
    User.create!(email: 'user@tamu.edu', display_name: 'Test User', provider: 'google_oauth2', uid: '12345')
  end
  let(:other_user) do
    User.create!(email: 'other@tamu.edu', display_name: 'Other User', provider: 'google_oauth2', uid: '67890')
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

  def create_channel(owner:, name:)
    Channel.create!(
      name: name, radius: 500, default_ttl: 30, user: owner,
      ecef_x: -606_693.0, ecef_y: -5_459_887.0, ecef_z: 3_229_843.0
    )
  end

  describe 'GET /my_channels' do
    context 'when user is logged in' do
      before { login_user }

      it 'returns success status' do
        get my_channels_path
        expect(response).to have_http_status(:success)
      end

      it "shows only the current user's channels" do
        create_channel(owner: user, name: 'My Own Channel')
        create_channel(owner: other_user, name: 'Someone Elses Channel')

        get my_channels_path

        expect(response.body).to include('My Own Channel')
        expect(response.body).not_to include('Someone Elses Channel')
      end
    end

    context 'when user is not logged in' do
      it 'redirects to root path' do
        get my_channels_path
        expect(response).to redirect_to(root_path)
      end
    end
  end
end
