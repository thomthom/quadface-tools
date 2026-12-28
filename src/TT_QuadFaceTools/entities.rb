#-------------------------------------------------------------------------------
#
# Thomas Thomassen
# thomas[at]thomthom[dot]net
#
#-------------------------------------------------------------------------------

module TT::Plugins::QuadFaceTools

  # Custom Exceptions

  # @since 0.2.0
  class InvalidQuadFace < StandardError; end


  # The methods that {QuadFace} and {Surface} have in common. Both represent one
  # or more connected native faces as one object.
  #
  # @abstract
  # @since 0.8.0
  class Entity

    # The sum of the areas of the native faces.
    #
    # @return [Float] Square inches.
    # @since 0.8.0
    def area
      @faces.inject( 0.0 ) { |sum, face| sum + face.area }
    end

    # The back material of the first native face.
    #
    # @return [Sketchup::Material,nil]
    # @since 0.8.0
    def back_material
      @faces[0].back_material
    end

    # Sets the back material of all native faces.
    #
    # @param [Sketchup::Material,String,Sketchup::Color,nil] new_material
    #
    # @return [Sketchup::Material]
    # @since 0.8.0
    def back_material=( new_material )
      for face in @faces
        face.back_material = new_material
      end
      face.back_material
    end

    # The native faces: one or two for a {QuadFace}, one or more for a {Surface}.
    #
    # @return [Array<Sketchup::Face>]
    # @since 0.8.0
    def faces
      @faces.dup
    end

    # Whether the native face is a part of this object.
    #
    # @param [Sketchup::Face] face
    #
    # @return [Boolean]
    # @since 0.8.0
    def include?( face )
      @faces.include?( face )
    end

    # @return [String]
    # @since 0.8.0
    def inspect
      name = self.class.name.split('::').last
      hex_id = TT.object_id_hex( self )
      "#<#{name}:#{hex_id}>"
    end

    # The front material of the first native face.
    #
    # @return [Sketchup::Material,nil]
    # @since 0.8.0
    def material
      @faces[0].material
    end

    # Sets the front material of all native faces.
    #
    # @param [Sketchup::Material,String,Sketchup::Color,nil] new_material
    #
    # @return [Sketchup::Material]
    # @since 0.8.0
    def material=( new_material )
      for face in @faces
        face.material = new_material
      end
      face.material
    end

    # @return [Sketchup::Model]
    # @since 0.8.0
    def model
      @faces[0].model
    end

    # The average of the normals of the native faces. It is not a unit vector when
    # the faces are not coplanar.
    #
    # @return [Geom::Vector3d]
    # @since 0.8.0
    def normal
      x = y = z = 0.0
      for face in @faces
        vector = face.normal
        x += vector.x
        y += vector.y
        z += vector.z
      end
      nfaces = @faces.size
      x /= nfaces
      y /= nfaces
      z /= nfaces
      Geom::Vector3d.new( x, y, z )
    end

    # The parent of the native faces.
    #
    # @return [Sketchup::ComponentDefinition,Sketchup::Model]
    # @since 0.8.0
    def parent
      @faces[0].parent
    end

    # Reverses all native faces.
    #
    # @return [self]
    # @since 0.8.0
    def reverse!
      for face in @faces
        face.reverse!
      end
      self
    end

  end # class Entity


  # Wrapper class for making handling of quad faces easier. Since a quad face
  # might be triangulated, this class allows the possibly multiple native
  # SketchUp entities to be treated as one object.
  #
  # A QuadFace is defined as:
  # * A face with four vertices, where no edge has the properties of a divider.
  # * Two triangular faces that share one edge with the properties of a divider,
  #   where no other edge has them.
  #
  # An edge has the properties of a divider when it is soft and smooth and
  # doesn't cast shadows. See {QuadFace.set_divider_props}.
  #
  # Use {EntitiesProvider#add_quad} to create new geometry, and
  # {EntitiesProvider} to find the quads among existing entities.
  #
  # @example Wrap a native face
  #   if TT::Plugins::QuadFaceTools::QuadFace.is?(face)
  #     quad = TT::Plugins::QuadFaceTools::QuadFace.new(face)
  #     quad.vertices.size # => 4
  #     quad.faces.size    # => 1, or 2 when the quad is triangulated
  #   end
  # @since 0.1.0
  class QuadFace < Entity

    # Whether the edge is soft and smooth and doesn't cast shadows. This looks only
    # at the properties of the edge. Use {QuadFace.dividing_edge?} to find out whether
    # the edge divides a quad.
    #
    # @param [Sketchup::Edge] edge
    #
    # @return [Boolean]
    # @since 0.4.0
    def self.divider_props?( edge )
      return false unless edge.soft?
      return false unless edge.smooth?
      return false if edge.casts_shadows?
      true
    end

    # Evaluates if the entity is the edge that divides a triangulated QuadFace.
    #
    # @see QuadFace
    #
    # @param [Sketchup::Entity] edge
    #
    # @return [Boolean]
    # @since 0.1.0
    def self.dividing_edge?( edge )
      return false unless edge.is_a?( Sketchup::Edge )
      return false unless self.divider_props?( edge )
      return false unless edge.faces.size == 2
      return false unless edge.faces.all? { |face| face.vertices.size == 3 }
      edge.faces.all? { |face| self.is?( face ) }
    end

    # Evaluates if the edge or vertex is part of a QuadFace.
    #
    # @param [Sketchup::Edge,Sketchup::Vertex] entity
    #
    # @return [Boolean]
    # @since 0.4.0
    def self.entity_in_quad?( entity )
      entity.faces.any? { |face| self.is?( face ) }
    end

    # Finds the QuadFace that has the given four vertices, in any order.
    #
    # @param [Array<Sketchup::Vertex>] vertices
    #
    # @return [QuadFace,nil] `nil` when there is no such quad.
    # @since 0.4.0
    def self.from_vertices( vertices )
      return nil unless vertices.size == 4
      vertex = vertices.first
      face = vertex.faces.find { |f|
        f.vertices.all? { |v| vertices.include?( v ) }
      }
      return nil unless face
      return nil unless self.is?( face )
      quad = self.new( face )
      return nil unless quad.vertices.all? { |v| vertices.include?( v ) }
      quad
    end

    # Evaluates if the entity is a face that forms part of a QuadFace.
    #
    # @see QuadFace
    #
    # @param [Sketchup::Entity] face
    #
    # @return [Boolean]
    # @since 0.1.0
    def self.is?( face )
      return false unless face.is_a?( Sketchup::Face )
      return false unless face.valid?
      vertex_count = face.vertices.size
      return false if vertex_count < 3
      return false if vertex_count > 4
      # Triangulated QuadFace needs special treatment.
      if vertex_count == 3
        edges = face.edges.select { |e| self.divider_props?( e ) }
        return false unless edges.size == 1
        dividing_edge = edges[0]
        return false unless dividing_edge.faces.size == 2
        other_face = ( dividing_edge.faces - [face] ).first
        return false unless other_face.vertices.size == 3
        edges = other_face.edges.select { |e| self.divider_props?( e ) }
        return false unless edges.size == 1
      end
      true
    end

    # @overload valid_geometry?(face)
    #   @param [Sketchup::Face] face
    ''
    # @overload valid_geometry?(face1, face2)
    #   @param [Sketchup::Face] face1
    #   @param [Sketchup::Face] face2
    #
    # @return [Boolean]
    # @since 0.1.0
    def self.valid_geometry?( *args )
      # (?) Unused?
      # Validate arguments
      unless (1..2).include?( args.size )
        raise ArgumentError, 'Must be one or two faces.'
      end
      unless args.all? { |e| e.is_a?( Sketchup::Face ) }
        raise ArgumentError, 'Must be faces.'
      end
      # Validate geometric properties
      if args.size == 1
        # Native QuadFace
        face = args[0]
        return false unless face.vertices.size == 4
      else
        # Triangulated QuadFace
        face1, face2 = args
        return false unless face1.vertices.size == 3
        return false unless face2.vertices.size == 3
        return false unless face1.edges.any? { |e| face2.edges.include?( e ) }
      end
      true
    end

    # Makes sure that the edge doesn't have the properties of a divider, by letting
    # it cast shadows. Other edges are not changed.
    #
    # @param [Sketchup::Edge] edge
    #
    # @return [Sketchup::Edge]
    # @since 0.4.0
    def self.set_border_props( edge )
      if self.divider_props?( edge )
        edge.casts_shadows = true
      end
      edge
    end

    # Gives the edge the properties of a divider: soft, smooth and without shadows.
    #
    # @param [Sketchup::Edge] edge
    #
    # @return [Sketchup::Edge]
    # @since 0.4.0
    def self.set_divider_props( edge )
      edge.soft = true
      edge.smooth = true
      edge.casts_shadows = false
      edge
    end

    # Makes an edge between faces soft and smooth, so that the quads on its sides
    # are shaded as one surface. The edge can still cast shadows, so it doesn't
    # become a divider. An edge with fewer than two faces is not changed.
    #
    # @param [Sketchup::Edge] edge
    #
    # @return [Sketchup::Edge]
    # @since 0.6.0
    def self.smooth_edge( edge )
      if edge.faces.size > 1
        edge.soft = true
        edge.smooth = true
        edge.hidden = false
      end
      edge
    end

    # Makes the edge hard and visible.
    #
    # @param [Sketchup::Edge] edge
    #
    # @return [Sketchup::Edge]
    # @since 0.6.0
    def self.unsmooth_edge( edge )
      edge.soft = false
      edge.smooth = false
      edge.hidden = false
      edge
    end

    # @note as of Version 0.6.0 this method does not validate the input entites.
    #   It is assumed they are all valid in order to maintain performance.
    #   Usually QuadFace.is? has been used to verify the entity anyway, so it
    #   would only mean double processing. In order to verify a created quad
    #   use #valid?.
    #
    # @overload new( quad_triangle )
    #   @param [Sketchup::Face] quad_triangle
    # @overload new( quad )
    #   @param [Sketchup::Face] quad
    # @overload new( triangle1, triangle2 )
    #   @param [Sketchup::Face] triangle1
    #   @param [Sketchup::Face] triangle2
    # @overload new( edge_diagonal )
    #   @param [Sketchup::Edge] edge_diagonal
    #
    # @since 0.1.0
    def initialize( *args )
      if args.size == 1
        entity = args[0]
        if entity.is_a?( Sketchup::Edge )
          # Diagonal
          @faces = entity.faces
        elsif entity.is_a?( Sketchup::Face )
          if entity.vertices.size == 4
            # Native quad.
            @faces = [ entity ]
          else
            # Triangle - find the other triangle.
            edge = entity.edges.find { |e| QuadFace.divider_props?( e ) }
            @faces = edge.faces
          end
        end
      elsif args.size == 2
        # Two triangles
        @faces = args
      else
        raise( ArgumentError, "Invalid number of arguments. ( #{args.size} out of 1..3 )" )
      end
    end

    # The average of the positions of the four vertices.
    #
    # @return [Geom::Point3d]
    # @since 0.9.0
    def centroid
      TT::Geom3d.average_point(positions)
    end

    # Finds an edge that the quad shares with another quad or face.
    #
    # @param [#edges] entity
    #
    # @return [Sketchup::Edge,nil]
    # @since 0.1.0
    def common_edge( entity )
      unless entity.respond_to?( :edges )
        raise( ArgumentError, 'Not a QuadFace or Sketchup::Face' )
      end
      other_edges = entity.edges
      edges.find { |edge| other_edges.include?( edge ) }
    end

    # Finds the quads connected to the quad's edges.
    #
    # @param [Array<Sketchup::Entity>] contraints
    #
    # @return [Array<QuadFace>]
    # @since 0.5.0
    def connected_quads( contraints = nil )
      connected = []
      for edge in edges
        for face in edge.faces
          next if faces.include?( face )
          next unless QuadFace.is?( face )
          quad = QuadFace.new( face )
          if contraints
            if quad.faces.all? { |f| contraints.include?( f ) }
              connected << quad
            end
          else
            connected << quad
          end
        end
      end
      connected
    end

    # Replaces the two triangles with one native face, if they are coplanar. The
    # materials and their UV mapping are kept.
    #
    # @return [Boolean] `false` when the quad is not planar or not triangulated.
    # @since 0.1.0
    def detriangulate!
      if @faces.size == 2 && planar?
        # Materials
        material_front = material()
        material_back = back_material()
        texture_on_front = material_front && material_front.texture
        texture_on_back  = material_back  && material_back.texture
        if texture_on_front || texture_on_back
          uv_front = uv_get()
          uv_back = uv_get( false )
        end
        # Erase divider
        divider().erase!
        @faces = @faces.select { |face| face.valid? }
        # Restore materials
        uv_set( material_front, uv_front ) if texture_on_front
        uv_set( material_back, uv_back, false ) if texture_on_back
        true
      else
        false
      end
    end

    # The edge between the two triangles.
    #
    # @return [Sketchup::Edge,nil] `nil` when the quad is not triangulated.
    # @since 0.3.0
    def divider
      if @faces.size == 1
        nil
      else
        face1, face2 = @faces
        ( face1.edges & face2.edges )[0]
      end
    end

    # Whether the edge runs in the opposite direction of the loop of its face.
    #
    # @param [Sketchup::Edge] edge An edge of the quad.
    #
    # @return [Boolean]
    # @since 0.1.0
    def edge_reversed?( edge )
      for face in @faces
        next unless face.edges.include?( edge )
        return edge.reversed_in?( face )
      end
    end

    # Returns the edge positions in the same order as the outer loop of the quad.
    #
    # @param [Sketchup::Edge] edge
    #
    # @return [Array<Geom::Point3d>]
    # @since 0.3.0
    def edge_positions( edge )
      edge_vertices( edge ).map { |vertex| vertex.position }
    end

    # Returns the edge vertices in the same order as the outer loop of the quad.
    #
    # @param [Sketchup::Edge] edge
    #
    # @return [Array<Sketchup::Vertex>]
    # @since 0.3.0
    def edge_vertices( edge )
      if edge_reversed?( edge )
        edge.vertices.reverse
      else
        edge.vertices
      end
    end

    # The four edges around the quad, without the divider. They are not sorted when
    # the quad is triangulated. Use {#outer_loop} for sorted edges.
    #
    # @return [Array<Sketchup::Edge>]
    # @since 0.1.0
    def edges
      result = []
      if @faces.size == 1
        result = @faces[0].edges
      else
        for face in @faces
          result.concat( face.edges.reject { |e| QuadFace.divider_props?( e ) } )
        end
      end
      result
    end

    # Erases the faces of the quad. The edges around it are kept.
    #
    # @return [nil]
    # @since 0.3.0
    def erase!
      if triangulated?
        divider().erase!
      else
        @faces[0].erase!
      end
    end

    # Moves the divider to the other diagonal. The native faces are replaced by new
    # ones. The materials and their UV mapping are kept.
    #
    # @return [Boolean] `false` when the quad is not triangulated.
    # @since 0.3.0
    def flip_edge
      if triangulated?
        verts = vertices()
        pts = verts.map { |v| v.position }
        div = divider()
        f1, f2 = @faces
        edges1 = f1.edges - [ div ]
        edges2 = f2.edges - [ div ]
        e1, e2 = edges1
        e3, e4 = edges2
        v1 = TT::Edges.common_vertex( e1, e2 )
        v2 = TT::Edges.common_vertex( e3, e4 )
        i1 = verts.index( v1 )
        # Materials
        material_front = material()
        material_back = back_material()
        texture_on_front = material_front && material_front.texture
        texture_on_back  = material_back  && material_back.texture
        if texture_on_front || texture_on_back
          uv_front = uv_get()
          uv_back = uv_get( false )
        end
        # Reorder points
        p1 = i1
        p2 = ( p1 + 1 ) % 4
        p3 = ( p2 + 1 ) % 4
        p4 = ( p3 + 1 ) % 4
        pt1 = pts[ p1 ]
        pt2 = pts[ p2 ]
        pt3 = pts[ p3 ]
        pt4 = pts[ p4 ]
        # Recreate quadface
        entities = div.parent.entities
        div.erase!
        face1 = entities.add_face( pt1, pt2, pt3 )
        face2 = entities.add_face( pt1, pt4, pt3 )
        @faces = [ face1, face2 ]
        div = ( face1.edges & face2.edges )[0]
        QuadFace.set_divider_props( div )
        # Restore materials
        if texture_on_front
          uv_set( material_front, uv_front )
        else
          self.material = material_front
        end
        if texture_on_back
          uv_set( material_back, uv_back, false )
        else
          self.back_material = material_back
        end
        true
      else
        false
      end
    end

    # The quad as a polygon mesh. A triangulated quad gives one polygon for each
    # triangle.
    #
    # @return [Geom::PolygonMesh]
    # @since 0.1.0
    def mesh
      if @faces.size == 1
        @faces[0].mesh
      else
        face1, face2 = @faces
        pm1 = face1.mesh
        pm2 = face2.mesh
        # Merge the polygon from face2 with face1.
        # (i) This assumes @faces contains two valid triangular faces.
        polygon = pm2.polygon_points_at( 1 )
        pm1.add_polygon( *polygon )
        pm1
      end
    end

    # The edge that follows the given edge in {#outer_loop}.
    #
    # @param [Sketchup::Edge] edge
    #
    # @return [Sketchup::Edge,nil] `nil` when the edge is not part of the quad.
    # @since 0.5.0
    def next_edge( edge )
      loop = outer_loop()
      index = loop.index( edge )
      return nil unless index
      next_index = ( index + 1 ) % 4
      loop[ next_index ]
    end

    # The quad on the other side of an edge.
    #
    # @param [Sketchup::Edge] edge An edge of the quad.
    #
    # @return [QuadFace,nil] `nil` when there is no quad, or when the edge doesn't
    #   have exactly two faces.
    # @since 0.1.0
    def next_face( edge )
      return nil unless edge.faces.size == 2
      quadfaces = edge.faces.reject! { |face| @faces.include?( face ) }
      return nil if quadfaces.nil? || quadfaces.empty?
      return nil unless valid_native_face?( quadfaces[0] )
      QuadFace.new( quadfaces[0] )
    end
    alias :next_quad :next_face

    # The edge on the opposite side of the quad.
    #
    # @param [Sketchup::Edge] edge An edge of the quad.
    #
    # @raise [ArgumentError] when the edge is not part of the quad.
    #
    # @return [Sketchup::Edge]
    # @since 0.1.0
    def opposite_edge( edge )
      edges = outer_loop()
      index = edges.index( edge )
      unless index
        raise ArgumentError, 'Edge not part of QuadFace loop.'
      end
      other_index = ( index + 2 ) % 4
      edges[ other_index ]
    end

    # The four edges around the quad in the order and direction of the loop of a
    # native face.
    #
    # @return [Array<Sketchup::Edge>]
    # @since 0.1.0
    def outer_loop
      if @faces.size == 1
        @faces[0].outer_loop.edges
      else
        sorted = TT::Edges.sort( edges ).uniq # .uniq due to a bug in TT_Lib 2.5
        # Ensure the edges run in the same direction as native outer loops.
        face = ( @faces & sorted[0].faces )[0]
        sorted.reverse! if sorted[0].reversed_in?( face )
        sorted
      end
    end

    # Whether the four vertices are on the same plane.
    #
    # @return [Boolean]
    # @since 0.2.0
    def planar?
      @faces.size == 1 || TT::Geom3d.planar_points?( vertices() )
    end

    # The positions of {#vertices}.
    #
    # @return [Array<Geom::Point3d>]
    # @since 0.4.0
    def positions
      vertices.map { |vertex| vertex.position }
    end

    # Whether the quad consists of two triangles.
    #
    # @return [Boolean]
    # @since 0.1.0
    def triangulated?
      @faces.size > 1
    end

    # Splits a native face into two triangles with a divider between them. The
    # materials and their UV mapping are kept.
    #
    # @return [Boolean] `false` when the quad was triangulated already.
    # @since 0.1.0
    def triangulate!
      if @faces.size == 1
        # Materials
        material_front = material()
        material_back = back_material()
        texture_on_front = material_front && material_front.texture
        texture_on_back  = material_back  && material_back.texture
        if texture_on_front || texture_on_back
          uv_front = uv_get()
          uv_back = uv_get( false )
        end
        # (?) Validation required?
        face = @faces[0]
        entities = face.parent.entities
        mesh = face.mesh
        # Ensure a triangulated quad's edges doesn't have the properties of a
        # divider. If any of them has, then uncheck the hidden property.
        face.edges.each { |edge|
          QuadFace.set_border_props( edge )
        }
        # Find the splitting segment.
        polygon1 = mesh.polygon_at( 1 ).map{ |i| i.abs }
        polygon2 = mesh.polygon_at( 2 ).map{ |i| i.abs }
        split = polygon1 & polygon2
        # Add edge at split
        split.map! { |index| mesh.point_at( index ) }
        edge = entities.add_line( *split )
        QuadFace.set_divider_props( edge )
        # Update references
        @faces = edge.faces
        # Restore materials
        uv_set( material_front, uv_front ) if texture_on_front
        uv_set( material_back, uv_back, false ) if texture_on_back
        true
      else
        false
      end
    end

    # Reads the UV mapping of one side of the quad.
    #
    # @param [Boolean] front `false` for the back side.
    #
    # @return [Hash{Sketchup::Vertex => Geom::Point3d}]
    # @since 0.4.0
    def uv_get( front = true )
      tw = Sketchup.create_texture_writer
      mapping = {}
      for face in @faces
        uvh = face.get_UVHelper
        for vertex in face.vertices
          next if mapping[ vertex ]
          if front
            uvq = uvh.get_front_UVQ( vertex.position )
          else
            uvq = uvh.get_back_UVQ( vertex.position )
          end
          mapping[ vertex ] = TT::UVQ.normalize( uvq )
        end
      end
      mapping
    end

    # Applies a material to one side of the quad, with a UV coordinate for each
    # vertex. A material without a texture is applied without the mapping.
    #
    # @example Map the texture once over the quad
    #   uvs = [[0, 0], [1, 0], [1, 1], [0, 1]].map { |u, v| Geom::Point3d.new(u, v, 1) }
    #   quad.uv_set(material, quad.vertices.zip(uvs).to_h)
    #
    # @param [Sketchup::Material,nil] new_material
    # @param [Hash{Sketchup::Vertex => Geom::Point3d}] mapping
    # @param [Boolean] front `false` for the back side.
    #
    # @return [Boolean] `false` when the material has no texture.
    # @since 0.4.0
    def uv_set( new_material, mapping, front = true )
      unless new_material && new_material.texture
        if front
          self.material = new_material
        else
          self.back_material = new_material
        end
        return false
      end
      for face in @faces
        uvs = []
        for vertex in face.vertices
          uvs << vertex.position
          uvs << mapping[ vertex ]
        end
        face.position_material( new_material, uvs, front )
      end
      true
    end

    # Whether the native faces exist and still form a quad. See {QuadFace} for the
    # definition.
    #
    # @return [Boolean]
    # @since 0.2.0
    def valid?
      if @faces.size == 1
        face = @faces[0]
        face.valid? &&
        face.vertices.size == 4 &&
        edges.all? { |e| !QuadFace.divider_props?( e ) }
      else
        @faces.size == 2 &&
        @faces.all? { |face|
          face.valid? &&
          face.vertices.size == 3
        } &&
        ( edge = @faces[0].edges & @faces[1].edges ).size == 1 &&
        QuadFace.divider_props?( edge[0] ) &&
        edge[0].faces.size == 2 &&
        edges.all? { |e| !QuadFace.divider_props?( e ) }
      end
    end

    # The four vertices, in the order of {#outer_loop}.
    #
    # @return [Array<Sketchup::Vertex>]
    # @since 0.1.0
    def vertices
      # .uniq because .sort_vertices return the first vertex twice when the eges
      # form a loop.
      TT::Edges.sort_vertices( outer_loop() ).uniq
    end

    private

    # @param [Sketchup::Face] face
    #
    # @return [Sketchup::Face]
    # @since 0.1.0
    def other_native_face( face )
      return nil unless face.vertices.size == 3
      edges = face.edges.select { |e| QuadFace.divider_props?( e ) }
      return nil unless edges.size == 1
      dividing_edge = edges[0]
      return nil unless dividing_edge.faces.size == 2
      dividing_edge.faces.find { |f| f != face }
    end

    # @param [Sketchup::Face] face
    #
    # @return [Boolean] for native quad
    # @return [Sketchup::Face,Nil,False] for triangualted quads
    # @since 0.1.0
    def valid_native_face?( face )
      return false unless face.is_a?( Sketchup::Face )
      vertex_count = face.vertices.size
      return false if vertex_count < 3
      return false if vertex_count > 4
      # Check for bordering soft edges. Triangulated QuadFaces should have one
      # soft edge - where it joins the other triangle.
      # Native quads should have none.
      if vertex_count == 3
        edges = face.edges.select { |e| QuadFace.divider_props?( e ) }
        return false unless edges.size == 1
        face2 = other_native_face( face )
      else
        true # Native Quad
      end
    end

  end # class Quadface


  # @since 0.1.0
  class VirtualQuadFace < QuadFace

    # @param [Sketchup::Face] triangle1
    # @param [Sketchup::Face] triangle2
    #
    # @since 0.1.0
    def initialize( triangle1, triangle2 )
      unless triangle1.is_a?( Sketchup::Face ) && triangle2.is_a?( Sketchup::Face )
        raise( InvalidQuadFace, 'Invalid faces.' )
      end
      @faces = [ triangle1, triangle2 ]
    end

    # @return [Array<Sketchup::Edge>]
    # @since 0.1.0
    def edges
      triangle1, triangle2 = @faces
      divider = triangle1.edges & triangle2.edges
      ( triangle1.edges + triangle2.edges ) - divider
    end

  end # class VirtualQuadFace


  # Connected native faces with dividers between them, treated as one polygon. This
  # is how an n-gon that is not planar is represented. See
  # {EntitiesProvider#add_surface}.
  # @since 0.7.0
  class Surface < Entity

    attr_reader :faces

    # @param [Sketchup::Entity] entities
    # @param [Boolean] sketchup_surface
    #
    # @return [Array<Sketchup::Entity, Surface>]
    # @since 0.7.0
    def self.get( entities, sketchup_surface = false  )
      cache = {}
      surfaces = []
      for e in entities.map
        next if cache.include?( e )
        if e.is_a?( Sketchup::Face )
          surface = Surface.new( e, sketchup_surface )
          for face in surface.faces
            cache[ face ] = face
          end
          surfaces << surface
        else
          surfaces << e
        end
      end
      surfaces
    end

    # @param [Sketchup::Face] face
    #
    # @since 0.7.0
    def initialize( face, sketchup_surface = false )
      @sketchup_surface = sketchup_surface
      @faces = get_surface( face )
    end

    # @return [Array<Sketchup::Edge>]
    # @since 0.7.0
    def edges
      @faces.map { |face| border_edges( face.edges ) }.flatten.uniq
    end

    # @since 0.7.0
    def erase!
      if triangulated?
        edges = @faces.map { |face| face.edges }.flatten.uniq
        edges.reject! { |edge| !QuadFace.divider_props?( edge ) }
        return nil if edges.empty?
        entities = edges[0].parent.entities
        entities.erase_entities( edges + @faces )
      else
        entities = @faces[0].parent.entities
        entities.erase_entities( @faces )
      end
    end

    # The loop of edges around the surface, in an array.
    #
    # @note Only one loop is found. For a surface with a hole that can be the loop
    #   around the hole.
    #
    # @return [Array<Array<Sketchup::Edge>>,nil] `nil` when the edges can't be sorted.
    # @since 0.7.0
    def loops
      # (!)
      #   Todo: Find all loops.
      loop = TT::Edges.sort( edges )
      ( loop ) ? [ loop ] : nil
    end

    # @param [Sketchup::Edge] source_edge
    # @param [Integer] offset
    #
    # @return [Sketchup::Edge]
    # @since 0.7.0
    def next_edge( source_edge, offset = 1 )
      sorted_edges = outer_loop
      index = sorted_edges.index( source_edge )
      return nil if index.nil?
      new_index = ( index + offset ) % sorted_edges.size
      sorted_edges[ new_index ]
    end

    # @return [Array<Sketchup::Edge>]
    # @since 0.7.0
    def outer_loop
      TT::Edges.sort( edges )
    end

    # @param [Sketchup::Edge] source_edge
    # @param [Integer] offset
    #
    # @return [Sketchup::Edge]
    # @since 0.7.0
    def prev_edge( source_edge, offset = 1 )
      sorted_edges = outer_loop
      index = sorted_edges.index( source_edge )
      return nil if index.nil?
      new_index = ( index - offset ) % sorted_edges.size
      sorted_edges[ new_index ]
    end

    # @return [Boolean]
    # @since 0.7.0
    def triangulated?
      @faces.size > 1
    end

    # @return [Array<Sketchup::Vertex>]
    # @since 0.7.0
    def vertices
      v = TT::Edges.sort_vertices( outer_loop )
      v.pop
      v
    end

    private

    # @param [Array<Sketchup::Edge>] edges
    #
    # @return [Array<Sketchup::Edge>]
    # @since 0.7.0
    def border_edges( edges )
      if @sketchup_surface
        edges.reject { |edge| edge.soft? }
      else
        edges.reject { |edge| QuadFace.divider_props?( edge ) }
      end
    end

    # @param [Sketchup::Face] face
    #
    # @return [Array<Sketchup::Face>]
    # @since 0.7.0
    def get_surface( face )
      surface = { face => face } # Use hash for speedy lookup
      stack = [ face ]
      until stack.empty?
        face = stack.shift
        edges = inner_edges( face.edges )
        for edge in edges
          for face in edge.faces
            next if surface.key?( face )
            stack << face
            surface[ face ] = face
          end
        end
      end
      surface.keys
    end

    # @param [Array<Sketchup::Edge>] edges
    #
    # @return [Array<Sketchup::Edge>]
    # @since 0.7.0
    def inner_edges( edges )
      if @sketchup_surface
        edges.select { |edge| edge.soft? }
      else
        edges.select { |edge| QuadFace.divider_props?( edge ) }
      end
    end

  end # class Surface


  # Manages QuadFace entities in a collection of native SketchUp entities. This is
  # the place to start for scripts that create quads or look for them.
  #
  # The internal lookup table of Sketchup::Face => QuadFace is built progressively
  # as the entities are accessed, in order to maintain performance.
  #
  # In some usage scenarios one will want to use {#analyse} to pre-build the
  # internal lookup table. For instance, {#quads} returns only the quads that have
  # been found so far, so {#analyse} needs to be called first to get all of them.
  #
  # {#each} on the other hand will convert the native faces to quads as it traverses
  # the collection. When the collection is traversed the next time this conversion
  # is not needed - therefore it's worth reusing the EntitiesProvider if possible.
  #
  # The methods of Sketchup::Entities that create, erase or transform entities,
  # such as `add_face`, `add_line` and `transform_entities`, can also be called on
  # the provider. It passes them on to {#parent}.
  #
  # @example Create quads in a group
  #   model = Sketchup.active_model
  #   model.start_operation('Add Quads', true)
  #   group = model.active_entities.add_group
  #   provider = TT::Plugins::QuadFaceTools::EntitiesProvider.new([], group.entities)
  #   a = Geom::Point3d.new(0, 0, 0)
  #   b = Geom::Point3d.new(10, 0, 0)
  #   c = Geom::Point3d.new(10, 10, 3)
  #   d = Geom::Point3d.new(0, 10, 0)
  #   quad = provider.add_quad(a, b, c, d)
  #   quad.triangulated? # => true, because the points are not on one plane
  #   model.commit_operation
  #
  # @example Find the quads in the active entities
  #   entities = Sketchup.active_model.active_entities
  #   provider = TT::Plugins::QuadFaceTools::EntitiesProvider.new(entities)
  #   provider.analyse
  #   quads = provider.quads
  #   other_faces = provider.faces - quads
  # @since 0.6.0
  class EntitiesProvider

    include Enumerable

    # @since 0.6.0
    attr_reader( :model, :parent )

    # @note Give the `parent` when `entities` is empty. The active entities are
    #   used otherwise, also when `entities` belongs to an empty group.
    #
    # @param [Sketchup::Entities,Sketchup::Selection,Array<Sketchup::Entity>] entities
    #   The entities to look for quads in.
    # @param [Sketchup::Entities] parent
    #   Where new geometry is added. The default is the parent of the first entity.
    # @since 0.6.0
    def initialize( entities = [], parent = nil )
      # (?) Find a way to keep face => quad mapping separate from 'collection'
      #     Then make [] and get() the same.
      #     Make QuadFaces link to an EntitiesProvider so its methods return
      #     quads from the EntitiesProvider.

      # To quickly access entities by class this Hash is used.
      @types = {
        Sketchup::Edge => {},
        Sketchup::Face => {},
        QuadFace => {}
      } # Class => Sketchup::Entity,QuadFace
      # Map native faces to QuadFace.
      @faces_to_quads = {} # Sketchup::Face => QuadFace
      # For quick access and lookup, store everything in a Hash table.
      if entities.length > 0
        for entity in entities
          cache_entity( entity )
        end
      end
      # Model and parent references
      @model = nil
      @parent = nil
      if parent.nil?
        if entities.length == 0
          @parent = Sketchup.active_model.active_entities
          @model = Sketchup.active_model
        else
          entity = entities[0]
          @parent = entity.parent.entities
          @model = entity.model
        end
      else
        @parent = parent
        @model = parent.model
      end
    end

    # @since 0.6.0
    def initialize_copy( source )
      # .dup and .clone calls this.
      super
      @faces_to_quads = @faces_to_quads.dup
      @types = @types.dup
      for klass, entities in @types
        @types[ klass ] = entities.dup
      end
    end

    # Define proxy object that pass the call through to the parent
    # Sketchup::Entities object.
    [
      :add_3d_text,
      :add_arc,
      :add_circle,
      :add_cline,
      :add_cpoint,
      :add_curve,
      :add_edges,
      :add_face,
      :add_faces_from_mesh,
      :add_group,
      :add_image,
      :add_instance,
      :add_line,
      :add_ngon,
      :add_text,
      :clear!,
      :erase_entities,
      :fill_from_mesh,
      :intersect_with,
      :transform_by_vectors,
      :transform_entities
    ].each { |method|
      define_method( method ) { |*args| parent.send( method, *args ) }
    }

    # Returns the entity from the EntitiesProvider. Any Sketchup::Face
    # entity that makes up a QuadFace will be returned as a QuadFace class.
    #
    # If the QuadFace exists in the EntitiesProvider collection it will be
    # reused.
    #
    # Any faces that forms a QuadFace not in the collection will return as
    # a QuadFace, but will *not* be added to the collection.
    #
    # This differs from #get which will add new QuadFace entities to the
    # collection.
    #
    # @overload []( entity )
    #   @param [Sketchup::Entity] entity
    # @overload []( entity1, entity2, ... )
    #   @param [Sketchup::Entity] entity1
    #   @param [Sketchup::Entity] entity2
    # @overload []( entities )
    #   @param [Enumerable<Sketchup::Entity>] entities
    #
    # @return [Sketchup::Entity,QuadFace]
    # @since 0.6.0
    def []( *args )
      if args.size == 1
        entity = args[0]
        if entity.is_a?( Enumerable )
          entity.map { |entity| get_entity( entity ) }
        else
          get_entity( entity )
        end
      else
        args.map { |entity| get_entity( entity ) }
      end
    end

    # Adds existing entities to the collection. This doesn't create geometry. Native
    # faces are not converted to QuadFaces before {#each} or {#analyse} is used.
    #
    # @overload add( entity )
    #   @param [Sketchup::Entity,QuadFace] entity
    # @overload add( entity1, entity2, ... )
    #   @param [Sketchup::Entity,QuadFace] entity1
    #   @param [Sketchup::Entity,QuadFace] entity2
    # @overload add( enumerable )
    #   @param [Enumerable] enumerable
    #
    # @return [Enumerable] The given entities.
    # @since 0.6.0
    def add( *args )
      if args.length == 1 && args[0].is_a?( Enumerable )
        entities = args[0]
      else
        entities = args
      end
      for entity in entities
        # (?) Verify parent?
        if entity.is_a?( QuadFace )
          # Special processing for QuadFaces.
          # If the quad's faces has already been added to the EntitiesProvider
          # then the already stored instance will be used.
          #
          # (?) Detect if any quads with two triangles share faces with another
          #     in case of invalid quads?
          if entity.faces.all? { |f| @faces_to_quads[ f ] }
            quad = @faces_to_quads[ entity.faces[0] ]
            cache_entity( quad )
          else
            cache_entity( entity )
          end
        else
          cache_entity( entity )
        end
      end # for
    end
    alias :<< :add

    # Creates a quad in {#parent}. When the points are on one plane it is a native
    # face. Otherwise it is two triangles with a dividing edge from the first point
    # to the third.
    #
    # The points must be Geom::Point3d objects. Arrays of numbers are not accepted.
    #
    # @note The new quad is not added to the collection of the provider. Use {#add}
    #   for that.
    #
    # @overload add_quad( points )
    #   @param [Array<Geom::Point3d>] points
    #     Four points in order around the quad. Three points give a triangle.
    # @overload add_quad( point1, point2, point3, point4 )
    #   @param [Geom::Point3d] point1
    #   @param [Geom::Point3d] point2
    #   @param [Geom::Point3d] point3
    #   @param [Geom::Point3d] point4
    # @overload add_quad( edges )
    #   @param [Array<Sketchup::Edge>] edges Four connected edges, in any order.
    # @overload add_quad( edge1, edge2, edge3, edge4 )
    #   @param [Sketchup::Edge] edge1
    #   @param [Sketchup::Edge] edge2
    #   @param [Sketchup::Edge] edge3
    #   @param [Sketchup::Edge] edge4
    # @overload add_quad( curve )
    #   @param [Sketchup::Curve] curve A curve with four vertices.
    #
    # @raise [ArgumentError] when the arguments can't make a quad.
    #
    # @return [QuadFace]
    # @return [Sketchup::Face] for three points.
    # @since 0.6.0
    def add_quad( *args )
      entities = parent
      # Array Argument
      if args.size == 1 && args[0].is_a?( Enumerable )
        args = args[0]
      end
      if args.size == 1 && args[0].is_a?( Sketchup::Curve )
        # Curve - a closed curve lists its first vertex twice.
        curve = args[0]
        points = curve.vertices.uniq.map { |v| v.position }
        if points.size != 4
          raise( ArgumentError, 'Curve must have four vertices. Cannot create Quad.' )
        end
      elsif args.size == 4 && args.all? { |a| a.is_a?( Sketchup::Edge ) }
        # Edges
        loop = TT::Edges.sort( args )
        vertices = TT::Edges.sort_vertices( loop )
        points = vertices.map { |v| v.position }
      elsif args.size == 4 && args.all? { |a| a.is_a?( Geom::Point3d ) }
        # Points
        points = args
      elsif args.size == 3 && args.all? { |a| a.is_a?( Geom::Point3d ) }
        # Triangle
        return parent.add_face( args )
      else
        raise( ArgumentError, 'Invalid arguments. Cannot create Quad.' )
      end
      # Create triangulated Quad if the quad is not planar.
      if TT::Geom3d.planar_points?( points )
        face = entities.add_face( points )
        QuadFace.new( face )
      else
        face1 = entities.add_face( points[0], points[1], points[2] )
        face2 = entities.add_face( points[0], points[2], points[3] )
        edge = ( face1.edges & face2.edges )[0]
        QuadFace.set_divider_props( edge )
        QuadFace.new( face1 )
      end
    end

    # Creates a polygon with any number of vertices in {#parent}. When the points are
    # on one plane it is a native face. Otherwise it is triangulated, with dividers
    # between the triangles.
    #
    # @param [Array<Geom::Point3d>] points In order around the polygon.
    #
    # @return [Surface]
    # @since 0.8.0
    def add_surface( points )
      entities = parent
      if TT::Geom3d.planar_points?( points )
        face = entities.add_face( points )
        Surface.new( face )
      else
        # Create a planar mesh to use for triangulation.
        plane = Geom.fit_plane_to_points( points )
        planar_points = points.map { |pt| pt.project_to_plane( plane ) }
        tempgroup = entities.add_group
        tempface = tempgroup.entities.add_face( planar_points )
        mesh = tempface.mesh
        tempgroup.erase!
        # Extract trangles.
        indexes = {}
        planar_points.each_with_index { |pt, i|
          index = mesh.point_index( pt )
          indexes[ index ] = points[ i ]
        }
        # Rebuild with original points.
        triangles = []
        for triangle in mesh.polygons
          triangle_points = triangle.map { |i| indexes[i.abs] }
          triangles << entities.add_face( triangle_points )
        end
        # Orient normals.
        stack = triangles.dup
        base_normal = stack.shift.normal
        until stack.empty?
          face = stack.shift
          if face.normal % base_normal < 0
            face.reverse!
          end
        end
        # Smooth inner edges.
        inner = []
        stack = triangles.dup
        until stack.empty?
          current = stack.shift
          for face in stack
            edges = face.edges & current.edges
            inner.concat( edges )
          end
        end
        inner.uniq!
        for edge in inner
          QuadFace.set_divider_props( edge )
        end
        # Return a Surface entity.
        Surface.new( triangles.first )
      end
    end

    # Returns all cached entities. The faces of a cached QuadFace are not included,
    # only the QuadFace.
    #
    # @return [Array<Sketchup::Entity,QuadFace>]
    # @since 0.6.0
    def all
      @types.values.map { |hash| hash.keys }.flatten
    end
    alias :to_a :all
    alias :to_ary :to_a

    # Processes the entities given to {#initialize} or {#add}, and builds the cache
    # with native entities and QuadFace entities. After this {#quads}, {#faces} and
    # the other methods that read the cache give the complete result.
    #
    # @return [nil]
    # @since 0.6.0
    def analyse
      for entity in all
        # The faces of a quad are cached together with the quad.
        next if @faces_to_quads[ entity ]
        if QuadFace.is?( entity )
          quad = QuadFace.new( entity )
          cache_entity( quad )
        else
          cache_entity( entity )
        end
      end
      nil
    end

    # Removes all entities from the collection. The model is not changed.
    #
    # @return [nil]
    # @since 0.6.0
    def clear
      @types = {
        Sketchup::Edge => {},
        Sketchup::Face => {},
        QuadFace => {}
      } # Class => Sketchup::Entity,QuadFace
      # Map native faces to QuadFace.
      @faces_to_quads = {}
      nil
    end

    # Returns all QuadFace entities from `entity.faces`.
    #
    # @param [#faces] entity For instance an edge or a vertex.
    #
    # @return [Array<QuadFace>]
    # @since 0.6.0
    def connected_quads( entity )
      quads = []
      for face in entity.faces
        e = get_entity( face ) # (?) Add to cache?
        quads << e if e.is_a?( QuadFace )
      end
      quads
    end

    # Sets the properties of the edges so that existing faces form a QuadFace.
    #
    # @overload convert_to_quad( native_quad )
    #   @param [Sketchup::Face] native_quad
    #
    # @overload convert_to_quad( triangle1, triangle2, edge )
    #   @param [Sketchup::Face] triangle1
    #   @param [Sketchup::Face] triangle2
    #   @param [Sketchup::Edge] edge Edge separating the two triangles.
    #
    # @return [QuadFace]
    # @since 0.6.0
    def convert_to_quad( *args )
      if args.size == 1
        face = args[0]
        for edge in face.edges
          if QuadFace.divider_props?( edge )
            QuadFace.set_border_props( edge )
          end
        end
        QuadFace.new( face )
      elsif args.size == 3
        # (?) Third edge argument required? Can be inferred by the two triangles.
        face1, face2, dividing_edge = args
        QuadFace.set_divider_props( dividing_edge )
        for face in [ face1, face2 ]
          for edge in face.edges
            next if edge == dividing_edge
            if QuadFace.divider_props?( edge )
              QuadFace.set_border_props( edge )
            end
          end
        end
        QuadFace.new( face1 )
      else
        raise ArgumentError, 'Incorrect number of arguments.'
      end
    end

    # Traverses the entities in the collection. Discovers and caches QuadFaces on
    # the fly. A QuadFace is yielded once, instead of its native faces.
    #
    # @yieldparam [Sketchup::Entity,QuadFace] entity
    # @since 0.6.0
    def each
      # Cache to ensure unprocessed quad's native faces doesn't return twice.
      skip = {}
      for entity in all
        if entity.is_a?( Sketchup::Face )
          next if skip[ entity ]
          if quad = @faces_to_quads[ entity ]
            # Existing Quad
            for face in quad.faces
              skip[ face ] = face
            end
            yield( quad )
          elsif QuadFace.is?( entity )
            # Unprocessed Quad
            quad = QuadFace.new( entity )
            cache_entity( quad )
            for face in quad.faces
              skip[ face ] = face
            end
            yield( quad )
          else
            # Native Face
            cache_entity( entity )
            yield( entity )
          end
        else
          # All other entities
          cache_entity( entity )
          yield( entity )
        end
      end
    end

    # Returns all the edges for the cached entities.
    #
    # Use {#analyse} prior to this when the full set is required.
    #
    # @return [Array<Sketchup::Edge>]
    # @since 0.6.0
    def edges
      @types[ Sketchup::Edge ].keys
    end

    # @return [Boolean]
    # @since 0.6.0
    def empty?
      all.empty?
    end

    # Returns all cached faces and QuadFaces.
    #
    # Use {#analyse} prior to this when the full set is required.
    #
    # @return [Array<Sketchup::Face,QuadFace>]
    # @since 0.6.0
    def faces
      @types[ QuadFace ].keys + @types[ Sketchup::Face ].keys
    end

    # Selects a loop of edges. Loop can be grown in steps.
    #
    # Currently using the Blender method - with exception of edges with no faces.
    #
    #
    # Blender
    #
    # Blender 2.58a
    # editmesh_mods.c
    # Line 1854
    #
    # selects or deselects edges that:
    # - if edges has 2 faces:
    #   - has vertices with valence of 4
    #   - not shares face with previous edge
    # - if edge has 1 face:
    #   - has vertices with valence 4
    #   - not shares face with previous edge
    #   - but also only 1 face
    # - if edge no face:
    #   - has vertices with valence 2
    #
    #
    # In Maya, an edge loop has the following properties:
    # * The vertices that connect the edges must have a valency equal to four.
    #   Valency refers to the number of edges connected to a particular vertex.
    # * The criteria for connecting the sequence is that the next edge in the
    #   sequence is the (i + 2nd) edge of the shared vertex, determined in order
    #   from the current edge (i).
    # * The sequence of edges (loop) can form either an open or closed path on the
    #   polygonal mesh.
    # * The start and end edges need not have a valency equal to four.
    #
    # @see http://download.autodesk.com/global/docs/maya2012/en_us/index.html?url=files/Polygon_selection_and_creation_Select_an_edge_loop.htm,topicNumber=d28e121344
    #
    # @todo Optimize is possible. Method is very slow!
    #
    # @param [Sketchup::Edge] origin_edge
    # @param [Boolean] step
    #
    # @return [Array<Sketchup::Edge>]
    # @since 0.6.0
    def find_edge_loop( origin_edge, step = false )
      raise ArgumentError, 'Invalid Edge' unless origin_edge.is_a?( Sketchup::Edge )
      # Find initial connected faces
      face_count = origin_edge.faces.size
      return [] unless ( 1..2 ).include?( face_count )
      faces = EntitiesProvider.new
      faces << get( origin_edge.faces ).map { |f| f.edges }.flatten
      # Find edge loop.
      step_limit = 0
      loop = {}
      stack = [ origin_edge ]
      i = 0
      until stack.empty?
        i+=1
        edge = stack.shift
        # Find connected edges
        next_vertices = []
        for v in edge.vertices
          edges = v.edges.reject { |e| is_diagonal?( e ) }
          next if edges.size > 4 # Stop at forks
          next if edges.any? { |e| loop.include?( e ) }
          next_vertices << v
        end
        # Add current edge to loop stack.
        loop[ edge ] = edge
        # Pick next edges
        valid_edges = 0
        for vertex in next_vertices
          for e in vertex.edges
            next if e == edge
            next if is_diagonal?( e )
            next if faces.include?( e )
            next if loop.include?( e )
            next unless e.faces.size == face_count
            valid_edges += 1
            stack << e
            faces << get( e.faces ).map { |f| f.edges }.flatten
          end # for e
        end # for vertex
        # Stop if the loop is step-grown.
        if step
          step_limit = valid_edges if edge == origin_edge
          break if loop.size > step_limit
        end
      end # until
      loop.keys
    end

    # Finds the edges that lie opposite each other in a row of quads, like the rungs
    # of a ladder.
    #
    # @param [Sketchup::Edge] origin_edge
    # @param [Boolean] step Only one step in each direction.
    #
    # @return [Array<Sketchup::Edge>] `origin_edge` is included.
    # @since 0.6.0
    def find_edge_ring( origin_edge, step = false )
      raise ArgumentError, 'Invalid Edge' unless origin_edge.is_a?( Sketchup::Edge )
      # Find initial connected QuadFaces
      return [] unless ( 1..2 ).include?( origin_edge.faces.size )
      quads = connected_quads( origin_edge )
      # Find ring loop
      selected_faces = []
      selected_edges = [ origin_edge ]
      for quad in quads
        current_quad = quad
        current_edge = current_quad.opposite_edge( origin_edge )
        until current_edge.nil?
          selected_faces << current_quad
          selected_edges << current_edge
          break if step
          # Look for more connected.
          current_quad = current_quad.next_face( current_edge )
          break unless current_quad # if nil
          current_edge = current_quad.opposite_edge( current_edge )
          # Stop if the entities has already been processed.
          break if selected_edges.include?( current_edge )
        end
      end
      selected_edges
    end

    # Finds the row of quads that continues in both directions from two neighbouring
    # quads.
    #
    # @param [QuadFace] quad1
    # @param [QuadFace] quad2 A quad that shares an edge with `quad1`.
    # @param [Boolean] step Only one step in each direction.
    #
    # @return [Array<Sketchup::Face>] The native faces of the quads, with the ones of
    #   `quad1` and `quad2`.
    # @since 0.6.0
    def find_face_loop( quad1, quad2, step = false )
      # Find initial entities.
      edge1 = quad1.common_edge( quad2 )
      edge2 = quad1.opposite_edge( edge1 )
      edge3 = quad2.opposite_edge( edge1 )
      # Prepare the stack.
      stack = []
      stack << [ quad1, edge2 ]
      stack << [ quad2, edge3 ]
      loop = quad1.faces + quad2.faces
      # Keep track of the faces processed.
      processed = {}
      quad1.faces.each { |f| processed[ f ] = f }
      quad2.faces.each { |f| processed[ f ] = f }
      # Find next quads.
      until stack.empty?
        quad, edge = stack.shift
        next_quad = quad.next_face( edge )
        next unless next_quad
        next if next_quad.faces.any? { |face| processed[ face ] }
        loop.concat( next_quad.faces )
        next_quad.faces.each { |f| processed[ f ] = f }
        unless step
          next_edge = next_quad.opposite_edge( edge )
          stack << [ next_quad, next_edge ]
        end
      end
      loop
    end

    # Finds the row of quads that crosses the given edge.
    #
    # @param [QuadFace] quad
    # @param [Sketchup::Edge] edge An edge of `quad`.
    #
    # @return [Array<Sketchup::Face>] The native faces of the quads. Empty when there
    #   is no quad on the other side of the edge.
    # @since 0.6.0
    def find_face_ring( quad, edge )
      entities = []
      quad2 = quad.next_quad( edge )
      entities.concat( find_face_loop( quad, quad2 ) ) if quad2
      entities
    end

    # Returns the entity from the EntitiesProvider. Any Sketchup::Face
    # entity that makes up a QuadFace will be returned as a QuadFace class.
    #
    # If the QuadFace exists in the EntitiesProvider collection it will be
    # reused.
    #
    # Any faces that forms a QuadFace not in the collection will return as
    # a QuadFace and added to the collection.
    #
    # This differs from #[] which will not add new QuadFace entities to the
    # collection.
    #
    # @overload get( entity )
    #   @param [Sketchup::Entity] entity
    # @overload get( entity1, entity2, ... )
    #   @param [Sketchup::Entity] entity1
    #   @param [Sketchup::Entity] entity2
    # @overload get( entities )
    #   @param [Enumerable<Sketchup::Entity>] entities
    #
    # @return [Sketchup::Entity,QuadFace]
    # @since 0.6.0
    def get( *args )
      if args.size == 1
        entity = args[0]
        if entity.is_a?( Enumerable )
          entity.map { |entity| get_entity( entity, true ) }
        else
          get_entity( entity, true )
        end
      else
        args.map { |entity| get_entity( entity, true ) }
      end
    end

    # Returns an array of all cached entities of the given class.
    #
    # Use {#analyse} prior to this when the full set is required.
    #
    # @param [Class] klass
    #
    # @return [Array<Sketchup::Entity,QuadFace>]
    # @since 0.6.0
    def get_by_type( klass )
      @types[ klass ] ||= {}
      @types[ klass ].keys
    end

    # Whether the entity is in the collection. A native face is also found when it is
    # part of a cached QuadFace.
    #
    # @param [Sketchup::Entity,QuadFace] entity
    #
    # @return [Boolean]
    # @since 0.6.0
    def include?( entity )
      if entities = @types[ entity.class ]
        entities.include?( entity ) ||
        @faces_to_quads.include?( entity )
      else
        @faces_to_quads.include?( entity )
      end
    end

    # @return [String]
    # @since 0.6.0
    def inspect
      hex_id = TT.object_id_hex( self )
      "#<#{self.class.name}:#{hex_id}>"
    end

    # Returns a boolean indicating whether the edge is the diagonal of a
    # triangulated QuadFace.
    #
    # @param [Sketchup::Edge] edge
    #
    # @return [Boolean]
    # @since 0.6.0
    def is_diagonal?( edge )
      return false unless edge.is_a?( Sketchup::Edge )
      return false unless QuadFace.divider_props?( edge )
      return false unless edge.faces.size == 2
      return false unless edge.faces.all? { |face| face.vertices.size == 3 }
      face1, face2 = edge.faces
      edges = ( face1.edges | face2.edges ) - [ edge ]
      edges.all? { |e| !QuadFace.divider_props?( e ) }
    end

    # The number of entities in {#all}.
    #
    # @return [Integer]
    # @since 0.6.0
    def length
      all.length
    end
    alias :size :length

    # Returns all cached entities, with the native faces instead of the QuadFaces.
    #
    # @return [Array<Sketchup::Entity>]
    # @since 0.6.0
    def native_entities
      entities = []
      for type, type_entities in @types
        if type == QuadFace
          entities.concat( type_entities.keys.map { |quad| quad.faces }.flatten )
        else
          entities.concat( type_entities.keys )
        end
      end
      entities
    end

    # Returns all native faces for the cached entities.
    #
    # Use {#analyse} prior to this when the full set is required.
    #
    # @return [Array<Sketchup::Face>]
    # @since 0.6.0
    def native_faces
      @faces_to_quads.keys + @types[ Sketchup::Face ].keys
    end

    # Returns all cached QuadFaces.
    #
    # Use {#analyse} prior to this when the full set is required. {#add_quad} doesn't
    # add its quads to the cache.
    #
    # @return [Array<QuadFace>]
    # @since 0.6.0
    def quads
      @types[ QuadFace ].keys
    end

    # Returns all the native faces for the cached QuadFaces.
    #
    # Use {#analyse} prior to this when the full set is required.
    #
    # @return [Array<Sketchup::Face>]
    # @since 0.6.0
    def quad_faces
      @faces_to_quads.keys
    end

    private

    # @param [Sketchup::Entity] entity
    #
    # @return [Sketchup::Entity]
    # @since 0.6.0
    def cache_entity( entity )
      entity_class = entity.class
      # Add to Type cache
      @types[ entity_class ] ||= {}
      @types[ entity_class ][ entity ] = entity
      # Add to Face => QuadFace mapping
      if entity.is_a?( QuadFace )
        for face in entity.faces
          @faces_to_quads[ face ] = entity
          @types[ Sketchup::Face ].delete( face )
        end
      end
      entity
    end

    # @param [Sketchup::Entity] entity
    # @param [Boolean] add_to_cache
    #
    # @return [Sketchup::Entity,QuadFace]
    # @since 0.6.0
    def get_entity( entity, add_to_cache = false )
      quad = @faces_to_quads[ entity ]
      if quad
        quad
      elsif QuadFace.is?( entity )
        quad = QuadFace.new( entity )
        if add_to_cache && @types[ Sketchup::Face ][ entity ].nil?
          cache_entity( quad )
        end
        quad
      else
        entity
      end
    end

  end # class EntitiesProvider

end # module
