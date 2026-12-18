require 'spec_helper'

describe 'User controller' do

  before(:each) do
    create_user
  end


  it "allows admin users to create new users" do
    expect {
      build(:json_user).save(:password => '123')
    }.not_to raise_error
  end


  it "reports an error when requesting a nonexistent user" do
    resp = get "/users/343439"
    expect(resp.status).to eq (404)
  end


  it "can give a list of users" do
    a_user = create(:user)
    users = JSONModel(:user).all(:page => 1)['results']
    expect(users.any? { |user| user.username == "admin" }).to be_truthy
    expect(users.any? { |user| user.username == "test1" }).to be_truthy
    expect(users.any? { |user| user.username == a_user.username }).to be_truthy
  end


  it "allows admin users to update existing usernames" do
    new_username = generate(:username)

    otheruser = build(:json_user)
    otheruser.save(:password => '123', :repo_id => nil)
    expect(otheruser.username).not_to eq(new_username)

    updated = build(:json_user, {:username => new_username})
    otheruser.update(updated.to_hash)
    expect(otheruser.username).to eq(new_username)
    otheruser.save(:password => '456', :repo_id => nil)
    user = JSONModel(:user).find(otheruser.id)
    expect(user.username).to eq(new_username)
  end


  it "allows usernames with hyphens" do
    user = build(:json_user, :username => "herman-toothrot")
    user.save(:password => '123')

    expect(user.username).to eq("herman-toothrot")
  end


  it "does allow anonymous users to create new users and hence become non-anonymous users" do
    expect {
      as_anonymous_user do
        build(:json_user).save(:password => '123')
      end
    }.not_to raise_error
  end


  it "rejects a login attempt against an unknown username" do
    post '/users/notauserXXXXXX/login', params = { "password" => "wrongpwXXXXX"}
    expect(last_response).not_to be_ok
    expect(last_response.status).to eq(403)
  end


  it "expects a password" do
    post '/users/test1/login', params = {}
    expect(last_response).not_to be_ok
    expect(last_response.status).to eq(400)
  end


  it "rejects a bad password" do
    post '/users/test1/login', params = { "password" => "wrongpwXXXXX"}
    expect(last_response).not_to be_ok
    expect(last_response.status).to eq(403)
  end


  it "returns a session id if login is successful" do
    post '/users/test1/login', params = { "password" => "password"}
    expect(last_response).to be_ok
    expect(JSON(last_response.body)["session"]).to match /^[0-9a-f]+$/
  end


  it "treats the username as case insensitive" do
    post '/users/TEST1/login', params = { "password" => "password"}
    expect(last_response).to be_ok
    expect(last_response.status).to eq(200)
  end


  it "rejects an invalid session" do
    get '/', params = {}, {"HTTP_X_ARCHIVESSPACE_SESSION" => "rubbish"}

    expect(last_response.status).to eq(412)
    expect(JSON(last_response.body)["code"]).to eq ('SESSION_GONE')
  end


  it "yields a list of the user's permissions" do
    repo = create(:repo)

    group = JSONModel(:group).from_hash("group_code" => "newgroup",
                                        "description" => "A test group")
    group.grants_permissions = ["transfer_repository"]
    group.member_usernames = ["test1"]
    id = group.save

    # as a part of the login process...
    post '/users/test1/login', params = { "password" => "password"}
    expect(last_response).to be_ok
    auth_response = JSON(last_response.body)
    expect(auth_response["user"]["permissions"][repo.uri]).to eq(["transfer_repository"])

    # But also with the user
    user = JSONModel(:user).find_by_uri(auth_response["user"]["uri"])
    expect(user.permissions[repo.uri]).to eq(["transfer_repository"])
  end


  it "allows admin users to create a user with a set of groups" do

    group_a = create(:json_group)
    group_b = create(:json_group)

    user = build(:json_user)
    user.save(:password => '123', "groups[]" => [group_a.uri, group_b.uri])

    expect(JSONModel(:group).find(group_a.id).member_usernames).to include(user.username)
    expect(JSONModel(:group).find(group_b.id).member_usernames).to include(user.username)

  end


  it "does not allow anonymous users to place themselves in groups" do

    group_a = create(:json_group)

    expect {
      as_anonymous_user do
        build(:json_user).save(:password => '123', "groups[]" => [group_a.uri])
      end
    }.to raise_error(AccessDeniedException)
  end


  it "throws an exception when a user is created with an invalid group" do
    expect {
      build(:json_user).save(:password => '123', "groups[]" => ["/repositories/0/groups/999999999"])
    }.to raise_error(RecordNotFound)

  end


  it "allows admin users to create other admin users" do
    user_id = build(:json_user, :is_admin => true).save('password' => '123')
    expect(User[:id => user_id].can?(:administer_system)).to be_truthy
  end


  it "doesn't let non-admins create admins" do
    as_anonymous_user do
      expect {
        user_id = build(:json_user, :is_admin => true).save('password' => '123')
      }.to raise_error(AccessDeniedException)
    end
  end


  it "can update an existing user" do
    user_id = build(:json_user, :is_admin => true).save('password' => '123')
    user = JSONModel(:user).find(user_id)

    user.is_admin = true
    user.name = "A New Name"
    user.save

    user = JSONModel(:user).find(user_id)
    expect(user.is_admin).to be_truthy
    expect(user.name).to eq("A New Name")
  end

  it "can update self, even if not admin" do
    user_id = build(:json_user).save('password' => '123')
    non_admin_user = JSONModel(:user).find(user_id)

    as_test_user(non_admin_user['username']) do
      non_admin_user.name = "A New Name"
      non_admin_user.save
    end

    user = JSONModel(:user).find(user_id)
    expect(user.name).to eq("A New Name")
  end

  it "does not allow self update to change admin flag" do
    user_id = build(:json_user).save('password' => '123')
    non_admin_user = JSONModel(:user).find(user_id)

    as_test_user(non_admin_user['username']) do
      non_admin_user.is_admin = true
      non_admin_user.save
    end

    user = JSONModel(:user).find(user_id)
    expect(user.is_admin).to_not be_truthy
  end

  it "does not allow self update to change groups" do
    user_id = build(:json_user).save('password' => '123')
    non_admin_user = JSONModel(:user).find(user_id)
    group = create(:json_group)

    as_test_user(non_admin_user['username']) do
      non_admin_user.save("groups[]" => [group.uri])
    end

    user = JSONModel(:user).find(user_id)
    expect(user.groups).to eq([])
  end

  it "does not allow self update to change pui viewer flag" do
    user_id = build(:json_user).save('password' => '123')
    non_admin_user = JSONModel(:user).find(user_id)

    as_test_user(non_admin_user['username']) do
      non_admin_user.is_pui_viewer = true
      non_admin_user.save
    end

    user = JSONModel(:user).find(user_id)
    expect(user.is_pui_viewer).to_not be_truthy
  end

  it "allows a user with manage_users permission (but not admin) to grant pui viewer access to another user" do
    manager = create(:user)

    RequestContext.open(:repo_id => Repository.global_repo_id) do
      group = Group.create_from_json(build(:json_group))
      group.grant('manage_users')
      group.add_user(manager)
    end

    user_id = build(:json_user).save('password' => '123')
    target_user = JSONModel(:user).find(user_id)

    as_test_user(manager.username) do
      target_user.is_pui_viewer = true
      target_user.save
    end

    user = JSONModel(:user).find(user_id)
    expect(user.is_pui_viewer).to be_truthy
  end

  it "does not allow a user without manage_users permission to grant pui viewer access to another user" do
    other_user = create(:user)

    user_id = build(:json_user).save('password' => '123')
    target_user = JSONModel(:user).find(user_id)

    as_test_user(other_user.username) do
      expect {
        target_user.is_pui_viewer = true
        target_user.save
      }.to raise_error(AccessDeniedException)
    end

    user = JSONModel(:user).find(user_id)
    expect(user.is_pui_viewer).to_not be_truthy
  end

  it "can log out a session" do
    post '/users/test1/login', params = { "password" => "password", "expiring" => "false" }
    expect(last_response).to be_ok

    session_headers = {"HTTP_X_ARCHIVESSPACE_SESSION" => JSON(last_response.body)["session"]}

    get '/', params = {}, session_headers
    expect(last_response).to be_ok

    # Now log it out
    post '/logout', params = {}, session_headers

    get '/', params = {}, session_headers
    expect(last_response.status).to eq(412)
  end

  describe "resending passwords to forgetful users" do

    let(:user) {
      user = build(:json_user, username: "murdoch", email: "murdoch@dark.city", is_admin: true)
      user.save(:password => 'shellbeach')
      user
    }

    before(:each) do
      allow(AppConfig).to receive(:[]).and_call_original
      allow(AppConfig).to receive(:[]).with(:frontend_url).and_return("http://foo.bar")
      allow(AppConfig).to receive(:[]).with(:allow_password_reset).and_return(true)
      allow(UserMailer).to receive(:send_reset_token).and_call_original
    end

    it "emails a user a token when they lose their password" do
      count = ActionMailer::Base.deliveries.count
      post "/users/reset-password", email: user.email
      expect(last_response).to be_ok
      expect(ActionMailer::Base.deliveries.count).to eq(count+1)
      msg = ActionMailer::Base.deliveries.last
      doc= Nokogiri::HTML.parse(msg.body.to_s)
      expect(doc.xpath("//a").first.attributes["href"].value).to match(/http:\/\/foo\.bar\/users\/murdoch\/[0-9a-z]{10,100}/i)
    end

    it "creates a session when the token is used and destroys it when the password is upated" do
      token = AuthenticationManager.generate_token(user.username)
      post "/users/#{user.username}/#{token}"
      expect(last_response).to be_ok
      expect(JSON(last_response.body)["session"]).to match /^[0-9a-f]+$/
      session_headers = {"HTTP_X_ARCHIVESSPACE_SESSION" => JSON(last_response.body)["session"]}

      get '/', params = {}, session_headers
      expect(last_response).to be_ok

      new_password = "she11b3ach"
      post "/users/#{user.id}/password", params = { password: new_password }, session_headers
      expect(last_response).to be_ok

      get '/', params = {}, session_headers
      expect(last_response.status).to eq(412)
    end

    it "returns a 400 error if password reset is not configured" do
      allow(AppConfig).to receive(:[]).with(:allow_password_reset).and_return(false)
      post "/users/reset-password", email: user.email
      expect(last_response.status).to eq(400)
    end
  end

  describe "pui parameter" do
    context "when pui is false (default)" do
      it "allows login for a user without view_pui permission" do
        post "/users/test1/login", {
          password: 'password',
          pui: false
        }

        expect(last_response.status).to eq(200)
        expect(JSON(last_response.body)["session"]).not_to be_nil
      end

      it "allows an ordinary GET request, unlike a pui_only-scoped session" do
        post "/users/admin/login", {
          password: 'admin',
          pui: false
        }

        session_token = JSON(last_response.body)["session"]

        get "/", params = {}, {"HTTP_X_ARCHIVESSPACE_SESSION" => session_token}
        expect(last_response.status).to eq(200)
      end
    end

    context "when pui is true" do
      it "allows login for a user with view_pui permission" do
        post "/users/admin/login", {
          password: 'admin',
          pui: true
        }

        expect(last_response.status).to eq(200)
        expect(JSON(last_response["session"])).not_to be_nil
      end

      it "rejects login for a user without view_pui permission" do
        post "/users/test1/login", {
          password: 'password',
          pui: true
        }

        expect(last_response.status).to eq(403)
        expect(JSON(last_response.body)["error"]).to eq("User does not have permission to view the PUI")
        expect(JSON(last_response.body)["code"]).to eq("PUI_PERMISSION_DENIED")
      end

      it "returns the generic login failure, not the PUI permission error, for a bad password" do
        post "/users/admin/login", {
          password: 'wrong',
          pui: true
        }

        expect(last_response.status).to eq(403)
        expect(JSON(last_response.body)["error"]).to eq("Login failed")
        expect(JSON(last_response.body)).not_to have_key("code")
      end

      it "creates a pui_only-scoped session, usable only for current-user and logout" do
        post "/users/admin/login", {
          password: 'admin',
          pui: true
        }

        session_token = JSON(last_response.body)["session"]
        pui_headers = {"HTTP_X_ARCHIVESSPACE_SESSION" => session_token}

        get "/users/current-user", params = {}, pui_headers
        expect(last_response.status).to eq(200)

        get "/", params = {}, pui_headers
        expect(last_response.status).to eq(403)
        expect(JSON(last_response.body)["code"]).to eq("PUI_SESSION_FORBIDDEN")

        post "/logout", params = {}, pui_headers
        expect(last_response.status).to eq(200)
      end
    end
  end

  describe "POST /users/current-user/pui-session" do
    it "mints a new, PUI-scoped session for a user with view_pui permission" do
      post "/users/admin/login", { password: "admin" }
      staff_token = JSON(last_response.body)["session"]

      as_test_user("admin") do
        post "/users/current-user/pui-session", {}, {"HTTP_X_ARCHIVESSPACE_SESSION" => staff_token}
      end

      expect(last_response.status).to eq(200)
      body = JSON(last_response.body)
      expect(body["username"]).to eq("admin")
      expect(body["session"]).to match(/^[0-9a-f]+$/)
    end

    it "rejects a user without view_pui permission" do
      as_test_user("test1") do
        post "/users/current-user/pui-session"
      end

      expect(last_response.status).to eq(403)
    end

    it "rejects an anonymous user" do
      as_anonymous_user do
        post "/users/current-user/pui-session"
      end

      expect(last_response.status).to eq(403)
    end

    it "the minted session is unusable for anything but current-user and logout" do
      post "/users/admin/login", { password: "admin" }
      staff_token = JSON(last_response.body)["session"]

      as_test_user("admin") do
        post "/users/current-user/pui-session", {}, {"HTTP_X_ARCHIVESSPACE_SESSION" => staff_token}
      end
      pui_session = JSON(last_response.body)["session"]
      pui_headers = {"HTTP_X_ARCHIVESSPACE_SESSION" => pui_session}

      get "/users/current-user", params = {}, pui_headers
      expect(last_response.status).to eq(200)

      get "/", params = {}, pui_headers
      expect(last_response.status).to eq(403)
      expect(JSON(last_response.body)["code"]).to eq("PUI_SESSION_FORBIDDEN")

      post "/logout", params = {}, pui_headers
      expect(last_response.status).to eq(200)
    end

    it "pairs the new session with the staff session that created it" do
      post "/users/admin/login", { password: "admin" }
      staff_token = JSON(last_response.body)["session"]

      as_test_user("admin") do
        post "/users/current-user/pui-session", {}, {"HTTP_X_ARCHIVESSPACE_SESSION" => staff_token}
      end
      pui_token = JSON(last_response.body)["session"]

      expect(Session.find(pui_token)[:parent_session]).to eq(Session.digest(staff_token))

      # the pairing must not put a usable token in the session table
      expect(Session.find(pui_token)[:parent_session]).to_not eq(staff_token)
    end

    it "supports multiple PUI sessions handed off from the same staff session (e.g. multiple tabs)" do
      post "/users/admin/login", { password: "admin" }
      staff_token = JSON(last_response.body)["session"]

      as_test_user("admin") do
        post "/users/current-user/pui-session", {}, {"HTTP_X_ARCHIVESSPACE_SESSION" => staff_token}
      end
      pui_token_1 = JSON(last_response.body)["session"]

      as_test_user("admin") do
        post "/users/current-user/pui-session", {}, {"HTTP_X_ARCHIVESSPACE_SESSION" => staff_token}
      end
      pui_token_2 = JSON(last_response.body)["session"]

      expect(pui_token_1).to_not eq(pui_token_2)
      expect(Session.find(pui_token_1)[:parent_session]).to eq(Session.digest(staff_token))
      expect(Session.find(pui_token_2)[:parent_session]).to eq(Session.digest(staff_token))
    end
  end

  describe "cross-app logout pairing" do
    def alive?(token)
      get "/users/current-user", params = {}, {"HTTP_X_ARCHIVESSPACE_SESSION" => token}
      last_response.status == 200
    end

    it "a staff-side logout also logs out the paired PUI session" do
      post "/users/admin/login", { password: "admin" }
      staff_token = JSON(last_response.body)["session"]

      as_test_user("admin") do
        post "/users/current-user/pui-session", {}, {"HTTP_X_ARCHIVESSPACE_SESSION" => staff_token}
      end
      pui_token = JSON(last_response.body)["session"]

      post "/logout", params = {}, {"HTTP_X_ARCHIVESSPACE_SESSION" => staff_token}

      expect(alive?(staff_token)).to be false
      expect(alive?(pui_token)).to be false
    end

    it "a PUI-side logout also logs out the paired staff session" do
      post "/users/admin/login", { password: "admin" }
      staff_token = JSON(last_response.body)["session"]

      as_test_user("admin") do
        post "/users/current-user/pui-session", {}, {"HTTP_X_ARCHIVESSPACE_SESSION" => staff_token}
      end
      pui_token = JSON(last_response.body)["session"]

      post "/logout", params = {}, {"HTTP_X_ARCHIVESSPACE_SESSION" => pui_token}

      expect(alive?(pui_token)).to be false
      expect(alive?(staff_token)).to be false
    end

    it "logs out normally when there is no paired session (e.g. a direct PUI login)" do
      post "/users/admin/login", { password: "admin", pui: true }
      pui_token = JSON(last_response.body)["session"]

      expect {
        post "/logout", params = {}, {"HTTP_X_ARCHIVESSPACE_SESSION" => pui_token}
      }.not_to raise_error

      expect(last_response.status).to eq(200)
      expect(alive?(pui_token)).to be false
    end

    it "logs out normally when the paired session is already gone" do
      post "/users/admin/login", { password: "admin" }
      staff_token = JSON(last_response.body)["session"]

      as_test_user("admin") do
        post "/users/current-user/pui-session", {}, {"HTTP_X_ARCHIVESSPACE_SESSION" => staff_token}
      end
      pui_token = JSON(last_response.body)["session"]

      # Expire the paired session out from under it first.
      Session.expire(pui_token)

      expect {
        post "/logout", params = {}, {"HTTP_X_ARCHIVESSPACE_SESSION" => staff_token}
      }.not_to raise_error

      expect(last_response.status).to eq(200)
      expect(alive?(staff_token)).to be false
    end

    it "a staff-side logout logs out every PUI session handed off from it, not just the most recent" do
      post "/users/admin/login", { password: "admin" }
      staff_token = JSON(last_response.body)["session"]

      as_test_user("admin") do
        post "/users/current-user/pui-session", {}, {"HTTP_X_ARCHIVESSPACE_SESSION" => staff_token}
      end
      pui_token_1 = JSON(last_response.body)["session"]

      as_test_user("admin") do
        post "/users/current-user/pui-session", {}, {"HTTP_X_ARCHIVESSPACE_SESSION" => staff_token}
      end
      pui_token_2 = JSON(last_response.body)["session"]

      post "/logout", params = {}, {"HTTP_X_ARCHIVESSPACE_SESSION" => staff_token}

      expect(alive?(staff_token)).to be false
      expect(alive?(pui_token_1)).to be false
      expect(alive?(pui_token_2)).to be false
    end

    # A staff session that lapses through inactivity is never "logged out", so
    # nothing runs to tidy up the PUI sessions handed off from it.  They are
    # invalidated by the parent check on their next request instead.
    it "invalidates a PUI session whose staff session expired rather than logged out" do
      post "/users/admin/login", { password: "admin" }
      staff_token = JSON(last_response.body)["session"]

      as_test_user("admin") do
        post "/users/current-user/pui-session", {}, {"HTTP_X_ARCHIVESSPACE_SESSION" => staff_token}
      end
      pui_token = JSON(last_response.body)["session"]

      expect(alive?(pui_token)).to be true

      # as `expire_old_sessions` would reap it
      Session.expire(staff_token)

      expect(alive?(pui_token)).to be false
      expect(Session.find(pui_token)).to be_nil
    end

    # The mirror of the case above.  `paired_session_ids` is only ever written
    # onto the staff session, so logging out from one PUI session reaches the
    # staff session but not the other PUI sessions handed off from it: the user
    # clicks Logout in one tab and stays logged in to the PUI in another.
    it "a PUI-side logout logs out every other PUI session handed off from the same staff session" do
      post "/users/admin/login", { password: "admin" }
      staff_token = JSON(last_response.body)["session"]

      as_test_user("admin") do
        post "/users/current-user/pui-session", {}, {"HTTP_X_ARCHIVESSPACE_SESSION" => staff_token}
      end
      pui_token_1 = JSON(last_response.body)["session"]

      as_test_user("admin") do
        post "/users/current-user/pui-session", {}, {"HTTP_X_ARCHIVESSPACE_SESSION" => staff_token}
      end
      pui_token_2 = JSON(last_response.body)["session"]

      # The user clicks Logout in the first tab.
      post "/logout", params = {}, {"HTTP_X_ARCHIVESSPACE_SESSION" => pui_token_1}

      expect(alive?(pui_token_1)).to be false
      expect(alive?(staff_token)).to be false
      expect(alive?(pui_token_2)).to be false
    end
  end

  describe "POST /users/:id/groups" do
    let(:target) { create(:user) }
    let(:manager) { create(:user) }
    let(:unknown_user) { Struct.new(:id).new(User.max(:id) + 1) }

    def group_for(code)
      JSONModel(:group).all(:group_code => code).first
    end

    def add_member(code, user)
      group = group_for(code)
      group.member_usernames = [user.username]
      group.save
    end

    def member_of?(code, user)
      JSONModel(:group).find(group_for(code).id).member_usernames.include?(user.username)
    end

    def update_groups(user, repo_id, groups = [])
      params = {"repo_id" => repo_id, "remove_groups" => groups.empty?}
      params["groups[]"] = groups unless groups.empty?
      post "/users/#{user.id}/groups", params
    end

    before(:each) do
      add_member("repository-archivists", target)
      add_member("repository-managers", manager)
    end

    it "lets a repository manager replace a user's groups in the repository" do
      as_test_user(manager.username) do
        update_groups(target, $repo_id, [group_for("repository-viewers").uri])
      end

      expect(last_response.status).to eq(200)
      expect(member_of?("repository-viewers", target)).to be true
      expect(member_of?("repository-archivists", target)).to be false
    end

    it "lets a repository manager remove a user from all groups in the repository" do
      as_test_user(manager.username) do
        update_groups(target, $repo_id)
      end

      expect(last_response.status).to eq(200)
      expect(member_of?("repository-archivists", target)).to be false
    end

    it "requires manage_repository in the repository" do
      viewer = create(:user)
      add_member("repository-viewers", viewer)

      as_test_user(viewer.username) do
        update_groups(target, $repo_id)
      end

      expect(last_response.status).to eq(403)
      expect(member_of?("repository-archivists", target)).to be true
    end

    it "requires a logged in user" do
      as_anonymous_user do
        update_groups(target, $repo_id)
      end

      expect(last_response.status).to eq(403)
      expect(member_of?("repository-archivists", target)).to be true
    end

    it "checks permissions before looking up the user", :aggregate_failures do
      viewer = create(:user)
      add_member("repository-viewers", viewer)

      as_test_user(viewer.username) do
        update_groups(unknown_user, $repo_id)
      end

      expect(last_response.status).to eq(403)

      as_anonymous_user do
        update_groups(unknown_user, $repo_id)
      end

      expect(last_response.status).to eq(403)
    end

    it "tells a repository manager when the user does not exist" do
      as_test_user(manager.username) do
        update_groups(unknown_user, $repo_id)
      end

      expect(last_response.status).to eq(404)
    end

    it "lets an administrator change groups in the global repository", :aggregate_failures do
      global_repo_id = Repository[:repo_code => Repository.GLOBAL].id
      admins = Group[:group_code => Group.ADMIN_GROUP_CODE, :repo_id => global_repo_id]
      admins_uri = JSONModel(:group).uri_for(admins.id, :repo_id => global_repo_id)

      as_test_user(User.ADMIN_USERNAME) do
        update_groups(target, global_repo_id, [admins_uri])
      end

      expect(last_response.status).to eq(200)
      expect(User[target.id].can?(:administer_system)).to be true
      expect(member_of?("repository-archivists", target)).to be true

      as_test_user(User.ADMIN_USERNAME) do
        update_groups(target, global_repo_id)
      end

      expect(last_response.status).to eq(200)
      expect(User[target.id].can?(:administer_system)).to be false
      expect(member_of?("repository-archivists", target)).to be true
    end

    it "does not let a repository manager change groups in the global repository" do
      admin_id = build(:json_user, :is_admin => true).save(:password => '123')

      as_test_user(manager.username) do
        update_groups(User[admin_id], Repository[:repo_code => Repository.GLOBAL].id)
      end

      expect(last_response.status).to eq(403)
      expect(User[admin_id].can?(:administer_system)).to be true
    end

    it "does not let a repository manager change groups in another repository" do
      other_repo = create(:unselected_repo)
      archivists = Group[:group_code => "repository-archivists", :repo_id => other_repo.id]
      archivists.add_user(target)

      as_test_user(manager.username) do
        update_groups(target, other_repo.id)
      end

      expect(last_response.status).to eq(403)
      expect(archivists.refresh.user.map(&:id)).to include(target.id)
    end

    it "requires an existing repository" do
      update_groups(target, Repository.max(:id) + 1)

      expect(last_response.status).to eq(400)
      expect(JSON(last_response.body)["error"]).to have_key("repo_id")
    end

    it "rejects anything but group URIs of the repository" do
      other_repo = create(:unselected_repo)
      other_viewers = Group[:group_code => "repository-viewers", :repo_id => other_repo.id]
      viewers = group_for("repository-viewers").uri

      [JSONModel(:group).uri_for(other_viewers.id, :repo_id => other_repo.id),
       viewers.sub("/groups/", "/accessions/"),
       "#{viewers}/extra",
       "repository-viewers"].each do |uri|
        as_test_user(manager.username) do
          update_groups(target, $repo_id, [viewers, uri])
        end

        expect(last_response.status).to eq(400)
        expect(member_of?("repository-archivists", target)).to be true
        expect(member_of?("repository-viewers", target)).to be false
      end
    end
  end
end
