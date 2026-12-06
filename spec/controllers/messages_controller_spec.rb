require 'rails_helper'

RSpec.describe MessagesController, type: :controller do
  let(:user) { User.create!(email: 'user@tamu.edu', display_name: 'Test User') }

  describe 'POST #create' do
    context 'when user is logged in' do
      before do
        session[:user_id] = user.id
      end

      it 'creates a message' do
        expect {
          post :create, params: {
            message: { body: 'Test message' },
            lat: 34.729847,
            lon: -86.5859011
          }
        }.to change(Message, :count).by(1)
      end

      it 'redirects to chat path on success' do
        post :create, params: {
          message: { body: 'Test message' },
          lat: 34.729847,
          lon: -86.5859011
        }
        expect(response).to redirect_to(chat_path)
      end

      context 'when body is blank' do
        it 'does not create a message' do
          expect {
            post :create, params: {
              message: { body: '' },
              lat: 34.729847,
              lon: -86.5859011
            }
          }.not_to change(Message, :count)
        end

        it 'redirects to chat path' do
          post :create, params: {
            message: { body: '' },
            lat: 34.729847,
            lon: -86.5859011
          }
          expect(response).to redirect_to(chat_path)
        end

        it 'sets flash alert with error message' do
          post :create, params: {
            message: { body: '' },
            lat: 34.729847,
            lon: -86.5859011
          }
          expect(flash[:alert]).to be_present
        end
      end

      it 'attaches uploaded images to the message' do
        tempfile = Tempfile.new([ 'test-image', '.png' ])
        tempfile.binmode
        tempfile.write("\x89PNG\r\n\x1a\n")
        tempfile.rewind
        uploaded_file = Rack::Test::UploadedFile.new(tempfile.path, 'image/png')

        post :create, params: {
          message: {
            body: 'Test message',
            images: [ uploaded_file ]
          },
          lat: 34.729847,
          lon: -86.5859011
        }

        expect(Message.last.images).to be_attached
        expect(Message.last.images.first.content_type).to eq('image/png')
      ensure
        tempfile&.close!
      end

      context 'when location cookies are set' do
        before do
          cookies[:ecef_x], cookies[:ecef_y], cookies[:ecef_z] = 4000000.0, 3000000.0, 2000000.0
        end

        it 'creates a message without specifying location' do
          expect {
            post :create, params: { message: { body: 'Cookie location message' } }
          }.to change(Message, :count).by(1)

          expect(Message.last.ecef_x).to be_present
          expect(Message.last.ecef_y).to be_present
          expect(Message.last.ecef_z).to be_present
        end
      end
    end

    context 'when user is not logged in' do
      it 'redirects to root path' do
        post :create, params: { message: { body: 'Test message' } }
        expect(response).to redirect_to(root_path)
      end
    end
  end

  describe 'DELETE #destroy' do
    let!(:message) { Message.create!(user: user, body: 'Test message', ecef_x: 4000000.0, ecef_y: 3000000.0, ecef_z: 2000000.0) }

    context 'when user is logged in' do
      before do
        session[:user_id] = user.id
      end

      it 'deletes the message' do
        expect {
          delete :destroy, params: { id: message.id }
        }.to change(Message, :count).by(-1)
      end

      it 'redirects to chat path' do
        delete :destroy, params: { id: message.id }
        expect(response).to redirect_to(chat_path)
      end
    end

    context 'when user is not logged in' do
      it 'redirects to root path' do
        delete :destroy, params: { id: message.id }
        expect(response).to redirect_to(root_path)
      end
    end

    context 'when message does not exist' do
      before do
        session[:user_id] = user.id
      end

      it 'raises an error' do
        expect {
          delete :destroy, params: { id: 99999 }
        }.to raise_error(ActiveRecord::RecordNotFound)
      end
    end

    it 'sets flash notice on successful deletion' do
      session[:user_id] = user.id
      delete :destroy, params: { id: message.id }
      expect(flash[:notice]).to eq('Message deleted')
    end
  end
end
