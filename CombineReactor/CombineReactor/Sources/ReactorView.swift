//
//  ReactorView.swift
//  CombineReactor
//
//  Created by 문종식 on 2026/09/25.
//

import Combine

public protocol ReactorView: AnyObject {
    associatedtype ReactorType: Reactor

    var reactor: ReactorType { get }
    var cancellables: Set<AnyCancellable> { get set }

    func bind(reactor: ReactorType)
}
