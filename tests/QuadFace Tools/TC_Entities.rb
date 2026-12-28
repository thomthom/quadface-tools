#-------------------------------------------------------------------------------
#
# Thomas Thomassen
# thomas[at]thomthom[dot]net
#
#-------------------------------------------------------------------------------

require 'testup/testcase'


class TC_Entities < TestUp::TestCase

  QFT = TT::Plugins::QuadFaceTools

  PLANAR = [[0, 0, 5], [9, 0, 5], [9, 9, 5], [0, 9, 5]].freeze
  NON_PLANAR = [[0, 0, 5], [9, 0, 5], [9, 9, 8], [0, 9, 5]].freeze


  def setup
    start_with_empty_model
    @entities = Sketchup.active_model.active_entities
    @provider = QFT::EntitiesProvider.new([], @entities)
  end

  def teardown
    # ...
  end


  def points(coordinates)
    coordinates.map { |coordinate| Geom::Point3d.new(*coordinate) }
  end

  def create_material(name, textured = false)
    material = Sketchup.active_model.materials.add(name)
    if textured
      path = File.join(__dir__, 'TC_ObjImporter', '01', 'CHECKER_V2.jpg')
      material.texture = path
    end
    material
  end

  def create_painted_quad(coordinates, textured = false)
    quad = @provider.add_quad(points(coordinates))
    @front = create_material('Front', textured)
    @back = create_material('Back', textured)
    if textured
      uvs = points([[0, 0, 1], [1, 0, 1], [1, 1, 1], [0, 1, 1]])
      mapping = quad.vertices.zip(uvs).to_h
      quad.uv_set(@front, mapping, true)
      quad.uv_set(@back, mapping, false)
    else
      quad.material = @front
      quad.back_material = @back
    end
    quad
  end

  def assert_painted(quad)
    assert_equal([@front], quad.faces.map(&:material).uniq)
    assert_equal([@back], quad.faces.map(&:back_material).uniq)
  end


  def test_add_quad_planar
    quad = @provider.add_quad(points(PLANAR))
    assert_kind_of(QFT::QuadFace, quad)
    assert(quad.valid?)
    refute(quad.triangulated?)
  end

  def test_add_quad_non_planar
    quad = @provider.add_quad(*points(NON_PLANAR))
    assert(quad.valid?)
    assert(quad.triangulated?)
    assert(QFT::QuadFace.dividing_edge?(quad.divider))
  end

  def test_add_quad_edges
    corners = points(NON_PLANAR)
    edges = corners.zip(corners.rotate).map { |a, b| @entities.add_line(a, b) }
    quad = @provider.add_quad(edges)
    assert(quad.valid?)
    assert_equal(5, @entities.grep(Sketchup::Edge).size)
  end

  def test_add_quad_closed_curve
    corners = points(NON_PLANAR)
    edges = @entities.add_curve(corners + [corners.first])
    quad = @provider.add_quad(edges.first.curve)
    assert(quad.valid?)
  end

  def test_add_quad_open_curve
    edges = @entities.add_curve(points(NON_PLANAR))
    quad = @provider.add_quad(edges.first.curve)
    assert(quad.valid?)
  end

  def test_add_quad_curve_with_too_few_vertices
    edges = @entities.add_curve(points(NON_PLANAR).first(3))
    assert_raises(ArgumentError) { @provider.add_quad(edges.first.curve) }
  end


  def test_analyse_does_not_list_quad_faces_as_native_faces
    @provider.add_quad(points(NON_PLANAR))
    provider = QFT::EntitiesProvider.new(@entities)
    provider.analyse
    assert_equal(1, provider.quads.size)
    assert_equal(provider.quads, provider.faces)
    assert_equal(2, provider.native_faces.size)
  end

  def test_each_after_analyse_yields_quad_once
    @provider.add_quad(points(NON_PLANAR))
    provider = QFT::EntitiesProvider.new(@entities)
    provider.analyse
    assert_equal(1, provider.grep(QFT::QuadFace).size)
  end

  def test_native_entities_is_flat
    @provider.add_quad(points(NON_PLANAR))
    provider = QFT::EntitiesProvider.new(@entities)
    provider.analyse
    assert_equal(@entities.to_a.size, provider.native_entities.size)
    assert_empty(@entities.to_a - provider.native_entities)
  end


  def test_flip_edge_keeps_materials
    quad = create_painted_quad(NON_PLANAR)
    assert(quad.flip_edge)
    assert(quad.valid?)
    assert_painted(quad)
  end

  def test_flip_edge_keeps_textures
    quad = create_painted_quad(NON_PLANAR, true)
    assert(quad.flip_edge)
    assert_painted(quad)
  end

  def test_triangulate_and_detriangulate_keep_textures
    quad = create_painted_quad(PLANAR, true)
    assert(quad.triangulate!)
    assert_painted(quad)
    assert(quad.detriangulate!)
    assert_painted(quad)
  end

  def test_uv_set_without_texture
    quad = @provider.add_quad(points(NON_PLANAR))
    front = create_material('Front')
    back = create_material('Back')
    refute(quad.uv_set(front, {}))
    refute(quad.uv_set(back, {}, false))
    assert_equal(front, quad.material)
    assert_equal(back, quad.back_material)
  end


  def test_surface_loops
    corners = points([[0, 0, 5], [9, 0, 5], [12, 5, 8], [9, 9, 5], [0, 9, 6]])
    surface = @provider.add_surface(corners)
    assert(surface.triangulated?)
    assert_equal(1, surface.loops.size)
    assert_equal(5, surface.loops.first.size)
  end

end # class
