require 'find'
require 'digest'
require 'json'
require 'csv'

def find_files(root, ignore_dirs = [])
  files = []
  Find.find(root) do |path|
    if File.directory?(path)
      if ignore_dirs.include?(path)
        Find.prune
      else
        next
      end
    else
      begin
        stat = File.stat(path)
        files << {
          path: path,
          size: stat.size,
          inode: stat.ino
        }
      rescue => e
        warn "Помилка: #{e}"
      end
    end
  end
  files
end

def group_duplicates(files)
  # 1. групуємо за розміром
  groups = files.group_by { |f| f[:size] }.select { |_size, arr| arr.size > 1 }

  result = []
  groups.each do |size, arr|
    # 2. групуємо за хешем
    hash_groups = arr.group_by do |f|
      Digest::MD5.file(f[:path]).hexdigest rescue nil
    end

    hash_groups.each do |_hash, files_arr|
      next if files_arr.nil? || files_arr.size < 2

      # 3. додаємо у звіт
      result << {
        size_bytes: size,
        saved_if_dedup_bytes: (files_arr.size - 1) * size,
        files: files_arr.map { |f| f[:path] }
      }
    end
  end
  result
end

if __FILE__ == $0
  root_dir = "."
  # ← зміни на потрібну папку
  ignore = ["./data/tmp"]

  files = find_files(root_dir, ignore)
  puts "Знайдено #{files.size} файлів"

  duplicates = group_duplicates(files)

  report = {
    scanned_files: files.size,
    groups: duplicates
  }

  # JSON
  File.write("duplicates.json", JSON.pretty_generate(report))

  # CSV
  CSV.open("duplicates.csv", "w") do |csv|
    csv << ["size_bytes", "saved_if_dedup_bytes", "files"]
    duplicates.each do |g|
      csv << [g[:size_bytes], g[:saved_if_dedup_bytes], g[:files].join(" | ")]
    end
  end

  puts "Звіт збережено у duplicates.json та duplicates.csv"
end



