# evm baseline helper
module EvmbaselinesHelper
  include CommonHelper

  # The description of a baseline for a row of the list: the text without its formatting, on
  # one line. The page of the baseline shows it formatted.
  #
  # @param [String] text description of a baseline, written in the text formatting of Redmine
  # @return [String] plain text (not html_safe: the view escapes it)
  def evm_plain_description(text)
    # without headings: Redmine adds a link with a paragraph sign to each heading
    fragment = Nokogiri::HTML5.fragment(textilizable(text, headings: false))
    # the links that open and close a {{collapse}} macro are not text of the description
    fragment.css("a.collapsible").remove
    # an image is shown as its name, or a description of images only would be an empty cell
    fragment.css("img").each do |image|
      image.replace(image.document.create_text_node(" #{evm_image_name(image)} "))
    end
    fragment.text.squish.truncate(200)
  end

  private

  # @param [Nokogiri::XML::Element] image img element
  # @return [String] its alternative text, or the name of its file
  def evm_image_name(image)
    image["alt"].presence || URI::DEFAULT_PARSER.unescape(File.basename(image["src"].to_s)).scrub
  end
end
