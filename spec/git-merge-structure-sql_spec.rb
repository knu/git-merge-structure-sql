require 'fileutils'
require 'tmpdir'

RSpec.describe StructureSqlMergeDriver do
  it "has a version number" do
    expect(StructureSqlMergeDriver::VERSION).not_to be nil
  end

  describe "--install=local" do
    around do |example|
      Dir.mktmpdir { |dir|
        Dir.chdir(dir) {
          system("git", "init", "-q") or raise "git init failed"
          Dir.mkdir('db')
          example.run
        }
      }
    end

    def install
      expect(system(
        { 'HOME' => Dir.pwd, 'XDG_CONFIG_HOME' => Dir.pwd, 'GIT_ATTR_NOSYSTEM' => '1' },
        File.realpath('../exe/git-merge-structure-sql', __dir__), '--install=local'
      )).to eq true
    end

    it "defines the driver without duplicating a project rule" do
      File.write('.gitattributes', "/db/structure.sql merge=merge-structure-sql\n")
      Dir.chdir('db') { install }

      expect(`git config --local merge.merge-structure-sql.driver`.chomp).to eq 'git-merge-structure-sql %A %O %B'
      expect(File.exist?('.git/info/attributes')).to eq false
    end

    it "respects db/.gitattributes and leaves existing local attributes alone" do
      File.write('db/.gitattributes', "structure.sql text merge=merge-structure-sql\n")
      File.write('.git/info/attributes', "*.rb text\n")
      install

      expect(File.read('.git/info/attributes')).to eq "*.rb text\n"
    end

    it "registers the driver once when the project rule does not apply" do
      File.write('.gitattributes', "other/structure.sql merge=merge-structure-sql\n")
      2.times { install }

      expect(File.read('.git/info/attributes')).to eq "structure.sql merge=merge-structure-sql\n"
    end

    it "registers the driver when a more specific rule selects another driver" do
      File.write('.gitattributes', "structure.sql merge=merge-structure-sql\n")
      File.write('db/.gitattributes', "structure.sql merge=other\n")
      install

      expect(File.read('.git/info/attributes')).to eq "structure.sql merge=merge-structure-sql\n"
    end
  end

  def test_merge(name)
    files_dir = File.realdirpath("fixtures/#{name}", __dir__)
    Dir.mktmpdir { |dir|
      FileUtils.cp(
        [
          File.join(files_dir, 'ours'),
          File.join(files_dir, 'base'),
          File.join(files_dir, 'theirs')
        ],
        dir
      )

      expect(
        system(
          File.realpath('../exe/git-merge-structure-sql', __dir__),
          File.join(dir, 'ours'),
          File.join(dir, 'base'),
          File.join(dir, 'theirs')
        )
      ).to eq true

      expect(
        File.read(File.join(dir, 'ours'))
      ).to eq File.read(File.join(files_dir, 'merged'))
    }
  end

  it "merges SQLite3 dump files" do
    test_merge('sqlite3')
  end

  it "merges newer MySQL dump files" do
    test_merge('mysql')
  end

  it "merges PostgreSQL dump files" do
    test_merge('postgresql')
  end

  it "merges newer PostgreSQL dump files" do
    test_merge("postgresql-leading-comma")
  end
end
